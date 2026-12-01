from __future__ import annotations

import json
from typing import Any

from fastapi import APIRouter, HTTPException, Query
from sqlalchemy import func, select

from app.dependencies import CurrentPrincipal, DbSession
from app.models import SyncChange, SyncOperation, SyncRecord, UserSession, UserSyncState, utc_now
from app.schemas import PushResult, SyncChangeResponse, SyncPullResponse, SyncPushRequest, SyncPushResponse, SyncStatusResponse

router = APIRouter(prefix="/sync", tags=["sync"])

MAX_PAYLOAD_BYTES = 16 * 1024
ALLOWED_ENTITIES = {"favorite", "reading_progress", "reading_bookmark", "tasbih_state"}


def _validate_record_identity(entity_type: str, record_id: str) -> None:
    if entity_type not in ALLOWED_ENTITIES:
        raise HTTPException(status_code=422, detail=f"Unsupported sync entity: {entity_type}")
    if not record_id or len(record_id) > 160 or record_id != record_id.strip():
        raise HTTPException(status_code=422, detail="Invalid sync record_id")
    if entity_type == "tasbih_state" and record_id != "main":
        raise HTTPException(status_code=422, detail="Tasbih record_id must be main")
    if entity_type == "reading_progress":
        parts = record_id.split("::", 1)
        if len(parts) != 2 or parts[0] not in {"quran", "library_book"} or not parts[1]:
            raise HTTPException(status_code=422, detail="Invalid reading progress record_id")


def validate_entity_payload(entity_type: str, record_id: str, payload: dict[str, Any]) -> dict[str, Any]:
    _validate_record_identity(entity_type, record_id)
    encoded = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    if len(encoded) > MAX_PAYLOAD_BYTES:
        raise HTTPException(status_code=413, detail="Sync record payload exceeds 16 KiB")

    def required_text(key: str, maximum: int) -> str:
        value = payload.get(key)
        if not isinstance(value, str) or not value.strip() or len(value) > maximum:
            raise HTTPException(status_code=422, detail=f"Invalid {entity_type}.{key}")
        return value.strip()

    if entity_type == "favorite":
        favorite_id = required_text("id", 160)
        if favorite_id != record_id:
            raise HTTPException(status_code=422, detail="Favorite id must match record_id")
        required_text("title", 300)
        required_text("category", 80)
        route = required_text("route", 300)
        route_path = route.split("?", 1)[0].split("#", 1)[0]
        if (
            not route.startswith("/") or route.startswith("//") or "://" in route
            or "\\" in route or any(ord(char) < 32 for char in route)
            or any(part == ".." for part in route_path.split("/"))
        ):
            raise HTTPException(status_code=422, detail="Favorite route must be a safe internal app path")
        description = payload.get("description", "")
        if not isinstance(description, str) or len(description) > 500:
            raise HTTPException(status_code=422, detail="Invalid favorite description")
    elif entity_type == "reading_progress":
        scope = required_text("scope", 40)
        if scope not in {"quran", "library_book"}:
            raise HTTPException(status_code=422, detail="Unsupported reading progress scope")
        target_id = required_text("targetId", 160)
        if record_id != f"{scope}::{target_id}":
            raise HTTPException(status_code=422, detail="Reading progress key must match its scope and targetId")
        position = payload.get("position")
        total = payload.get("totalUnits")
        if isinstance(position, bool) or not isinstance(position, int) or position < 0:
            raise HTTPException(status_code=422, detail="Invalid reading position")
        if total is not None and (isinstance(total, bool) or not isinstance(total, int) or total < position):
            raise HTTPException(status_code=422, detail="Invalid reading totalUnits")
    elif entity_type == "reading_bookmark":
        bookmark_id = required_text("id", 160)
        if bookmark_id != record_id:
            raise HTTPException(status_code=422, detail="Bookmark id must match record_id")
        target_type = required_text("targetType", 40)
        if target_type not in {"quran_ayah", "quran_surah", "library_chapter", "audio_track"}:
            raise HTTPException(status_code=422, detail="Unsupported bookmark targetType")
        required_text("targetId", 200)
        required_text("title", 300)
        subtitle = payload.get("subtitle")
        if subtitle is not None and (not isinstance(subtitle, str) or len(subtitle) > 300):
            raise HTTPException(status_code=422, detail="Invalid bookmark subtitle")
        position = payload.get("position")
        if position is not None and (isinstance(position, bool) or not isinstance(position, int) or position < 0):
            raise HTTPException(status_code=422, detail="Invalid bookmark position")
    elif entity_type == "tasbih_state":
        count = payload.get("count")
        if isinstance(count, bool) or not isinstance(count, int) or not 0 <= count <= 999999:
            raise HTTPException(status_code=422, detail="Invalid Tasbih state")
    return payload


def _current_revision(db, user_id: str) -> int:
    state = db.scalar(select(UserSyncState).where(UserSyncState.user_id == user_id).with_for_update())
    if state is None:
        state = UserSyncState(user_id=user_id, revision=0)
        db.add(state)
        db.flush()
    return state.revision


def _next_revision(db, user_id: str) -> int:
    state = db.scalar(select(UserSyncState).where(UserSyncState.user_id == user_id).with_for_update())
    if state is None:
        state = UserSyncState(user_id=user_id, revision=0)
        db.add(state)
        db.flush()
    state.revision += 1
    return state.revision


@router.post("/push", response_model=SyncPushResponse)
def push(payload: SyncPushRequest, principal: CurrentPrincipal, db: DbSession):
    results: list[PushResult] = []
    try:
        for operation in payload.operations:
            op_id = str(operation.operation_id)
            previous = db.scalar(
                select(SyncOperation).where(
                    SyncOperation.user_id == principal.user.id,
                    SyncOperation.operation_id == op_id,
                )
            )
            if previous is not None:
                results.append(PushResult.model_validate(previous.response_json))
                continue

            _validate_record_identity(operation.entity_type, operation.record_id)
            if operation.action.value == "upsert":
                clean_payload = validate_entity_payload(operation.entity_type, operation.record_id, operation.payload or {})
            else:
                clean_payload = None

            current = db.scalar(
                select(SyncRecord).where(
                    SyncRecord.user_id == principal.user.id,
                    SyncRecord.entity_type == operation.entity_type,
                    SyncRecord.record_id == operation.record_id,
                ).with_for_update()
            )
            current_version = current.version if current is not None else 0
            if current_version != operation.base_version:
                result = PushResult(
                    operation_id=op_id,
                    status="conflict",
                    version=current_version,
                    server_payload=current.payload if current and current.deleted_at is None else None,
                    server_deleted=bool(current and current.deleted_at is not None),
                )
            else:
                now = utc_now()
                next_version = current_version + 1
                deleted_at = now if operation.action.value == "delete" else None
                if current is None:
                    current = SyncRecord(
                        user_id=principal.user.id,
                        entity_type=operation.entity_type,
                        record_id=operation.record_id,
                        payload=clean_payload,
                        version=next_version,
                        deleted_at=deleted_at,
                        updated_at=now,
                    )
                    db.add(current)
                else:
                    current.payload = clean_payload
                    current.version = next_version
                    current.deleted_at = deleted_at
                    current.updated_at = now
                cursor = _next_revision(db, principal.user.id)
                db.add(SyncChange(
                    user_id=principal.user.id,
                    cursor=cursor,
                    entity_type=operation.entity_type,
                    record_id=operation.record_id,
                    action=operation.action.value,
                    payload=clean_payload,
                    version=next_version,
                    created_at=now,
                ))
                result = PushResult(operation_id=op_id, status="applied", version=next_version, cursor=cursor)
            db.add(SyncOperation(
                user_id=principal.user.id,
                operation_id=op_id,
                response_json=result.model_dump(mode="json"),
            ))
            results.append(result)
        db.commit()
    except Exception:
        db.rollback()
        raise

    server_cursor = _current_revision(db, principal.user.id)
    return SyncPushResponse(results=results, server_cursor=server_cursor)


@router.get("/changes", response_model=SyncPullResponse)
def pull(
    principal: CurrentPrincipal,
    db: DbSession,
    cursor: int = Query(default=0, ge=0),
    limit: int = Query(default=200, ge=1, le=500),
):
    server_cursor = _current_revision(db, principal.user.id)
    if cursor > server_cursor:
        raise HTTPException(status_code=400, detail="Sync cursor is ahead of the server")
    rows = db.scalars(
        select(SyncChange)
        .where(SyncChange.user_id == principal.user.id, SyncChange.cursor > cursor)
        .order_by(SyncChange.cursor.asc())
        .limit(limit + 1)
    ).all()
    has_more = len(rows) > limit
    page = rows[:limit]
    next_cursor = page[-1].cursor if page else cursor
    changes = [
        SyncChangeResponse(
            cursor=row.cursor,
            entity_type=row.entity_type,
            record_id=row.record_id,
            action=row.action,
            payload=row.payload,
            version=row.version,
            created_at=row.created_at,
        )
        for row in page
    ]
    return SyncPullResponse(changes=changes, next_cursor=next_cursor, server_cursor=server_cursor, has_more=has_more)


@router.get("/status", response_model=SyncStatusResponse)
def status(principal: CurrentPrincipal, db: DbSession):
    cursor = _current_revision(db, principal.user.id)
    active_sessions = db.scalar(
        select(func.count()).select_from(UserSession).where(
            UserSession.user_id == principal.user.id,
            UserSession.revoked_at.is_(None),
            UserSession.expires_at > utc_now(),
        )
    ) or 0
    return SyncStatusResponse(server_cursor=cursor, active_sessions=active_sessions)
