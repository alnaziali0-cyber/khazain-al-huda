from __future__ import annotations

from datetime import timezone
import hashlib
import json
import re
from uuid import uuid4
from urllib.parse import urlparse

from fastapi import APIRouter, HTTPException, Query, status
from sqlalchemy import func, select, update
from sqlalchemy.exc import IntegrityError

from app.dependencies import AdminPrincipal, DbSession, EditorPrincipal
from app.models import AdminAuditEvent, EditorialAuditEvent, EditorialDeliveryEvent, EditorialContent, User, utc_now
from app.schemas import (
    AdminUserResponse,
    EditorialAuditResponse,
    EditorialDeliveryChange,
    EditorialDeliveryPage,
    EditorialDeliveryStatus,
    EditorialContentResponse,
    EditorialCreateRequest,
    EditorialRejectRequest,
    EditorialStatus,
    EditorialType,
    EditorialUpdateRequest,
    PublicEditorialContentResponse,
    RoleUpdateRequest,
    UserRole,
)

admin_router = APIRouter(prefix="/admin", tags=["administration"])
editorial_router = APIRouter(prefix="/editorial", tags=["editorial workflow"])
MAX_DELIVERY_PAYLOAD_BYTES = 5 * 1024 * 1024


def _user_response(user: User) -> AdminUserResponse:
    return AdminUserResponse(
        id=user.id,
        email=user.email,
        role=UserRole(user.role),
        is_active=user.is_active,
        email_verified=user.email_verified_at is not None,
        created_at=user.created_at,
    )


def _content_response(item: EditorialContent) -> EditorialContentResponse:
    return EditorialContentResponse.model_validate({
        "id": item.id,
        "content_type": item.content_type,
        "content_key": item.content_key,
        "title": item.title,
        "body": item.body,
        "source_metadata": item.source_metadata,
        "status": item.status,
        "version": item.version,
        "created_by": item.created_by,
        "updated_by": item.updated_by,
        "reviewed_by": item.reviewed_by,
        "rejection_reason": item.rejection_reason,
        "created_at": item.created_at,
        "updated_at": item.updated_at,
        "published_at": item.published_at,
    })


def _audit(db, item: EditorialContent, actor_id: str, action: str, old_status: str | None, new_status: str | None, note: str | None = None):
    db.add(EditorialAuditEvent(
        content_id=item.id,
        actor_user_id=actor_id,
        action=action,
        from_status=old_status,
        to_status=new_status,
        note=note,
    ))


def _validate_source_for_publication(metadata: dict) -> None:
    source = metadata.get("source") if isinstance(metadata, dict) else None
    if not isinstance(source, dict):
        raise HTTPException(status_code=422, detail="A structured source object is required before approval")
    required = ("source_name", "author", "edition", "locator", "rights_status", "rights_reference")
    for key in required:
        value = source.get(key)
        if not isinstance(value, str) or not value.strip() or len(value) > 500:
            raise HTTPException(status_code=422, detail=f"Source metadata field '{key}' is required")
    if source["rights_status"] not in {"public_domain", "open_license", "permission_granted", "first_party"}:
        raise HTTPException(status_code=422, detail="Content rights must be explicitly declared before approval")
    if len(source["rights_reference"].strip()) < 5:
        raise HTTPException(status_code=422, detail="A rights reference is required")
    evidence_urls = [source.get("license_url"), source.get("source_url")]
    valid_evidence = False
    for value in evidence_urls:
        if value is None or value == "":
            continue
        if not isinstance(value, str) or len(value) > 2048:
            raise HTTPException(status_code=422, detail="Source and license URLs must be bounded HTTPS URLs")
        parsed = urlparse(value.strip())
        if parsed.scheme.lower() != "https" or not parsed.hostname or parsed.username or parsed.password:
            raise HTTPException(status_code=422, detail="Source and license URLs must be credential-free HTTPS URLs")
        try:
            _ = parsed.port
        except ValueError as exc:
            raise HTTPException(status_code=422, detail="Source URL port is invalid") from exc
        valid_evidence = True
    if not valid_evidence:
        raise HTTPException(status_code=422, detail="An HTTPS source or rights evidence URL is required")


def _content_metadata(item: EditorialContent) -> dict:
    metadata = item.source_metadata if isinstance(item.source_metadata, dict) else {}
    value = metadata.get("content_metadata", {})
    return value if isinstance(value, dict) else {}


def _validate_typed_content(item: EditorialContent) -> None:
    """Validate the shape required by each device-side typed repository."""
    metadata = _content_metadata(item)
    is_json_int = lambda value: isinstance(value, int) and not isinstance(value, bool)
    if item.content_type == "quran":
        number = metadata.get("surahNumber")
        ayahs = metadata.get("ayahs")
        if not is_json_int(number) or not 1 <= number <= 114:
            raise HTTPException(status_code=422, detail="Quran content requires content_metadata.surahNumber (1..114)")
        if not isinstance(ayahs, list) or not ayahs or len(ayahs) > 286:
            raise HTTPException(status_code=422, detail="Quran content requires 1..286 ayahs")
        for index, ayah in enumerate(ayahs, 1):
            if not isinstance(ayah, dict) or not is_json_int(ayah.get("numberInSurah")) or ayah.get("numberInSurah") != index:
                raise HTTPException(status_code=422, detail=f"Quran ayah sequence is invalid at ayah {index}")
            if not isinstance(ayah.get("text"), str) or not ayah["text"].strip() or len(ayah["text"]) > 2000:
                raise HTTPException(status_code=422, detail=f"Quran ayah text is invalid at ayah {index}")
            global_number = ayah.get("numberInQuran")
            if global_number is not None and (not is_json_int(global_number) or global_number < 1):
                raise HTTPException(status_code=422, detail=f"Quran global ayah number is invalid at ayah {index}")
        global_numbers = [a.get("numberInQuran") for a in ayahs if a.get("numberInQuran") is not None]
        if any(b <= a for a, b in zip(global_numbers, global_numbers[1:])):
            raise HTTPException(status_code=422, detail="Quran global ayah numbering must be increasing")
        revelation = metadata.get("revelationType")
        if revelation is not None and revelation not in {"meccan", "medinan"}:
            raise HTTPException(status_code=422, detail="revelationType must be meccan or medinan")
        if metadata.get("hasBasmala") is not None and not isinstance(metadata.get("hasBasmala"), bool):
            raise HTTPException(status_code=422, detail="hasBasmala must be boolean")
    elif item.content_type in {"dua", "ziyarat"}:
        category = metadata.get("categoryKey")
        allowed = ({"daily", "morning_evening", "prayer_taqibat", "munajat", "occasions", "general"}
                   if item.content_type == "dua" else
                   {"ahl_albayt", "weekdays", "occasions", "shrines", "general"})
        if category not in allowed:
            raise HTTPException(status_code=422, detail="Valid content_metadata.categoryKey is required")
        if category == "occasions":
            occasion_key, occasion_label = metadata.get("occasionKey"), metadata.get("occasionLabel")
            if not isinstance(occasion_key, str) or not re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,79}", occasion_key):
                raise HTTPException(status_code=422, detail="A valid occasionKey is required")
            if not isinstance(occasion_label, str) or not 2 <= len(occasion_label.strip()) <= 120:
                raise HTTPException(status_code=422, detail="A valid occasionLabel is required")
        weekday = metadata.get("weekdayIndex")
        if item.content_type == "ziyarat" and category == "weekdays":
            if not is_json_int(weekday) or not 1 <= weekday <= 7:
                raise HTTPException(status_code=422, detail="weekdayIndex 1..7 is required for weekday ziyarat")
        elif weekday is not None:
            raise HTTPException(status_code=422, detail="weekdayIndex is only valid for weekday ziyarat")
        sequence = metadata.get("sequenceNumber")
        if sequence is not None and (not is_json_int(sequence) or not 1 <= sequence <= 100000):
            raise HTTPException(status_code=422, detail="sequenceNumber must be between 1 and 100000")
    elif item.content_type == "library":
        book = metadata.get("book")
        chapters = book.get("chapters") if isinstance(book, dict) else None
        if not isinstance(book, dict) or not isinstance(chapters, list) or not 1 <= len(chapters) <= 500:
            raise HTTPException(status_code=422, detail="Library publication requires book metadata and 1..500 chapters")
        if not isinstance(book.get("category"), str) or not book["category"].strip() or len(book["category"]) > 120:
            raise HTTPException(status_code=422, detail="Library book category is required")
        total_chars = 0
        numbers = []
        ids = set()
        for chapter in chapters:
            if not isinstance(chapter, dict):
                raise HTTPException(status_code=422, detail="Library chapter must be an object")
            number, title, body = chapter.get("number"), chapter.get("title"), chapter.get("text")
            if not is_json_int(number) or number < 1 or not isinstance(title, str) or not title.strip() or len(title) > 300:
                raise HTTPException(status_code=422, detail="Library chapter number and title are required")
            if not isinstance(body, str) or not body.strip() or len(body) > 200000:
                raise HTTPException(status_code=422, detail="Library chapter text is invalid or too long")
            page_start, page_end = chapter.get("pageStart"), chapter.get("pageEnd")
            if page_start is not None and (not is_json_int(page_start) or page_start < 1):
                raise HTTPException(status_code=422, detail="Library chapter pageStart must be a positive integer")
            if page_end is not None and (not is_json_int(page_end) or page_end < 1):
                raise HTTPException(status_code=422, detail="Library chapter pageEnd must be a positive integer")
            if page_start is not None and page_end is not None and page_end < page_start:
                raise HTTPException(status_code=422, detail="Library chapter page range is invalid")
            chapter_id = chapter.get("id", str(number))
            if not isinstance(chapter_id, str) or not chapter_id.strip() or chapter_id in ids:
                raise HTTPException(status_code=422, detail="Library chapter IDs must be unique strings")
            ids.add(chapter_id)
            numbers.append(number)
            total_chars += len(body)
        if sorted(numbers) != list(range(1, len(numbers) + 1)):
            raise HTTPException(status_code=422, detail="Library chapters must be sequential from 1")
        if total_chars > 4 * 1024 * 1024:
            raise HTTPException(status_code=413, detail="Library publication exceeds the 4 MiB text limit")
    elif item.content_type == "audio":
        track = metadata.get("track")
        if not isinstance(track, dict):
            raise HTTPException(status_code=422, detail="Audio publication requires content_metadata.track")
        stream = track.get("streamUrl")
        parsed = urlparse(stream) if isinstance(stream, str) else None
        if parsed is None or parsed.scheme.lower() != "https" or not parsed.hostname or parsed.username or parsed.password or len(stream) > 2048:
            raise HTTPException(status_code=422, detail="Audio streamUrl must be a credential-free HTTPS URL")
        if track.get("category") not in {"quran", "dua", "ziyarat", "other"}:
            raise HTTPException(status_code=422, detail="Audio category is invalid")
        duration = track.get("durationMs")
        if duration is not None and (not is_json_int(duration) or not 1 <= duration <= 86400000):
            raise HTTPException(status_code=422, detail="Audio durationMs is invalid")
        for field in ("artist", "collection"):
            value = track.get(field, "")
            if not isinstance(value, str) or len(value) > 200:
                raise HTTPException(status_code=422, detail=f"Audio {field} is invalid")
        artwork = track.get("artworkUrl")
        if artwork is not None:
            artwork_url = urlparse(artwork) if isinstance(artwork, str) else None
            if artwork_url is None or artwork_url.scheme.lower() != "https" or not artwork_url.hostname or artwork_url.username or artwork_url.password or len(artwork) > 2048:
                raise HTTPException(status_code=422, detail="Audio artworkUrl must be a credential-free HTTPS URL")
        mime_type = track.get("mimeType", "application/octet-stream")
        if not isinstance(mime_type, str) or not mime_type.strip() or len(mime_type) > 120:
            raise HTTPException(status_code=422, detail="Audio mimeType is invalid")
        checksum = track.get("sha256")
        if checksum is not None and (not isinstance(checksum, str) or not re.fullmatch(r"[a-fA-F0-9]{64}", checksum)):
            raise HTTPException(status_code=422, detail="Audio sha256 must contain 64 hexadecimal characters")
    elif item.content_type == "tasbih":
        counter = metadata.get("counter", {})
        if not isinstance(counter, dict):
            raise HTTPException(status_code=422, detail="Tasbih counter metadata must be an object")
        target = counter.get("targetCount")
        if target is not None and (not isinstance(target, int) or not 1 <= target <= 1000000):
            raise HTTPException(status_code=422, detail="Tasbih targetCount is outside the supported range")


def _safe_public_metadata(item: EditorialContent) -> dict:
    metadata = item.source_metadata if isinstance(item.source_metadata, dict) else {}
    source = metadata.get("source")
    allowed_source = {
        "source_name", "author", "edition", "locator", "rights_status",
        "rights_reference", "source_url", "license_url",
    }
    public_source = {
        key: value.strip()[:2048 if key in {"source_url", "license_url"} else 500]
        for key, value in (source.items() if isinstance(source, dict) else [])
        if key in allowed_source and isinstance(value, str) and value.strip()
    }
    content = _content_metadata(item)
    allowed_content = {
        "quran": {"surahNumber", "ayahs", "revelationType", "hasBasmala"},
        "dua": {"categoryKey", "occasionKey", "occasionLabel", "sequenceNumber"},
        "ziyarat": {"categoryKey", "occasionKey", "occasionLabel", "weekdayIndex", "sequenceNumber"},
        "library": {"book"}, "audio": {"track"}, "tasbih": {"counter"},
        "article": {"categoryKey", "tags"},
    }.get(item.content_type, set())
    public_content = {key: value for key, value in content.items() if key in allowed_content}
    return {"source": public_source, "content_metadata": public_content}


def _delivery_snapshot(item: EditorialContent) -> dict:
    return {
        "id": item.id,
        "content_type": item.content_type,
        "content_key": item.content_key,
        "title": item.title,
        "body": item.body,
        "source_metadata": {"source": _safe_public_metadata(item)["source"]},
        "content_metadata": _safe_public_metadata(item)["content_metadata"],
        "version": item.version,
        "published_at": item.published_at.isoformat() if item.published_at else None,
    }


def _delivery_snapshot_size_bytes(item: EditorialContent) -> int:
    canonical = json.dumps(
        _delivery_snapshot(item),
        ensure_ascii=False,
        sort_keys=True,
        separators=(",", ":"),
    )
    return len(canonical.encode("utf-8"))


def _append_delivery_event(db, item: EditorialContent, action: str) -> None:
    payload = _delivery_snapshot(item) if action == "publish" else {
        "id": item.id, "content_type": item.content_type, "content_key": item.content_key,
        "version": item.version,
    }
    db.add(EditorialDeliveryEvent(
        content_id=item.id, content_type=item.content_type, content_key=item.content_key,
        action=action, version=item.version, payload_json=payload, created_at=utc_now(),
    ))


@admin_router.get("/users", response_model=list[AdminUserResponse])
def list_users(
    principal: AdminPrincipal,
    db: DbSession,
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0, le=100000),
):
    users = db.scalars(select(User).order_by(User.created_at.desc()).offset(offset).limit(limit)).all()
    return [_user_response(user) for user in users]


@admin_router.patch("/users/{user_id}/role", response_model=AdminUserResponse)
def update_user_role(
    user_id: str,
    payload: RoleUpdateRequest,
    principal: AdminPrincipal,
    db: DbSession,
):
    if user_id == principal.user.id:
        raise HTTPException(status_code=409, detail="Administrators cannot change their own role")
    target = db.get(User, user_id)
    if target is None:
        raise HTTPException(status_code=404, detail="User not found")
    previous_role = target.role
    if previous_role == "admin" and payload.role.value != "admin" and target.is_active:
        active_admins = db.scalars(
            select(User).where(User.role == "admin", User.is_active.is_(True))
            .order_by(User.id).with_for_update()
        ).all()
        if len(active_admins) <= 1:
            raise HTTPException(status_code=409, detail="The last active administrator cannot be demoted")
    target.role = payload.role.value
    db.add(AdminAuditEvent(
        actor_user_id=principal.user.id,
        target_user_id=target.id,
        action="role_changed",
        details={"from": previous_role, "to": payload.role.value},
    ))
    db.commit()
    return _user_response(target)


@admin_router.patch("/users/{user_id}/active", response_model=AdminUserResponse)
def set_user_active(
    user_id: str,
    active: bool,
    principal: AdminPrincipal,
    db: DbSession,
):
    if user_id == principal.user.id and not active:
        raise HTTPException(status_code=409, detail="Administrators cannot deactivate their own account")
    target = db.get(User, user_id)
    if target is None:
        raise HTTPException(status_code=404, detail="User not found")
    if target.role == "admin" and target.is_active and not active:
        active_admins = db.scalars(
            select(User).where(User.role == "admin", User.is_active.is_(True))
            .order_by(User.id).with_for_update()
        ).all()
        if len(active_admins) <= 1:
            raise HTTPException(status_code=409, detail="The last active administrator cannot be disabled")
    target.is_active = active
    if not active:
        from app.models import UserSession
        db.execute(update(UserSession).where(
            UserSession.user_id == target.id, UserSession.revoked_at.is_(None)
        ).values(revoked_at=utc_now()))
    db.add(AdminAuditEvent(
        actor_user_id=principal.user.id,
        target_user_id=target.id,
        action="user_activated" if active else "user_deactivated",
        details={"active": active},
    ))
    db.commit()
    return _user_response(target)


@admin_router.get("/audit")
def admin_audit(
    principal: AdminPrincipal,
    db: DbSession,
    limit: int = Query(default=100, ge=1, le=200),
):
    rows = db.scalars(select(AdminAuditEvent).order_by(AdminAuditEvent.created_at.desc()).limit(limit)).all()
    return [{
        "id": row.id,
        "actor_user_id": row.actor_user_id,
        "target_user_id": row.target_user_id,
        "action": row.action,
        "details": row.details,
        "created_at": row.created_at.isoformat(),
    } for row in rows]


@editorial_router.post("/items", response_model=EditorialContentResponse, status_code=status.HTTP_201_CREATED)
def create_editorial_item(payload: EditorialCreateRequest, principal: EditorPrincipal, db: DbSession):
    item = EditorialContent(
        content_type=payload.content_type.value,
        content_key=payload.content_key,
        title=payload.title,
        body=payload.body,
        source_metadata=payload.source_metadata,
        status="draft",
        version=1,
        created_by=principal.user.id,
        updated_by=principal.user.id,
    )
    db.add(item)
    db.flush()
    _audit(db, item, principal.user.id, "created", None, "draft")
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="Content key already exists for this content type")
    return _content_response(item)


@editorial_router.get("/items", response_model=list[EditorialContentResponse])
def list_editorial_items(
    principal: EditorPrincipal,
    db: DbSession,
    status_filter: EditorialStatus | None = Query(default=None, alias="status"),
    content_type: EditorialType | None = None,
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0, le=100000),
):
    statement = select(EditorialContent)
    if status_filter is not None:
        statement = statement.where(EditorialContent.status == status_filter.value)
    if content_type is not None:
        statement = statement.where(EditorialContent.content_type == content_type.value)
    items = db.scalars(statement.order_by(EditorialContent.updated_at.desc()).offset(offset).limit(limit)).all()
    return [_content_response(item) for item in items]


@editorial_router.get("/items/{item_id}", response_model=EditorialContentResponse)
def get_editorial_item(item_id: str, principal: EditorPrincipal, db: DbSession):
    item = db.get(EditorialContent, item_id)
    if item is None:
        raise HTTPException(status_code=404, detail="Editorial item not found")
    return _content_response(item)


@editorial_router.patch("/items/{item_id}", response_model=EditorialContentResponse)
def update_editorial_item(
    item_id: str,
    payload: EditorialUpdateRequest,
    principal: EditorPrincipal,
    db: DbSession,
):
    item = db.scalar(select(EditorialContent).where(EditorialContent.id == item_id).with_for_update())
    if item is None:
        raise HTTPException(status_code=404, detail="Editorial item not found")
    if principal.user.role != "admin" and item.created_by != principal.user.id:
        raise HTTPException(status_code=403, detail="Editors may update only their own content")
    if item.status not in {"draft", "rejected", "withdrawn"}:
        raise HTTPException(status_code=409, detail="Only draft, rejected or withdrawn content can be edited")
    if item.version != payload.expected_version:
        raise HTTPException(
            status_code=409,
            detail="Content has changed since it was loaded. Refresh and review the latest version.",
            headers={"X-Current-Version": str(item.version)},
        )
    previous = item.status
    if payload.title is not None:
        item.title = payload.title.strip()
    if payload.body is not None:
        item.body = payload.body.strip()
    if payload.source_metadata is not None:
        item.source_metadata = payload.source_metadata
    item.status = "draft"
    item.rejection_reason = None
    item.reviewed_by = None
    item.updated_by = principal.user.id
    item.updated_at = utc_now()
    item.version += 1
    _audit(db, item, principal.user.id, "updated", previous, "draft")
    db.commit()
    return _content_response(item)


@editorial_router.post("/items/{item_id}/submit", response_model=EditorialContentResponse)
def submit_editorial_item(item_id: str, principal: EditorPrincipal, db: DbSession):
    item = db.scalar(select(EditorialContent).where(EditorialContent.id == item_id).with_for_update())
    if item is None:
        raise HTTPException(status_code=404, detail="Editorial item not found")
    if principal.user.role != "admin" and item.created_by != principal.user.id:
        raise HTTPException(status_code=403, detail="Editors may submit only their own content")
    if item.status not in {"draft", "rejected", "withdrawn"}:
        raise HTTPException(status_code=409, detail="Only draft, rejected or withdrawn content can be submitted")
    old = item.status
    item.status = "in_review"
    item.updated_at = utc_now()
    item.updated_by = principal.user.id
    item.version += 1
    _audit(db, item, principal.user.id, "submitted", old, "in_review")
    db.commit()
    return _content_response(item)


@editorial_router.post("/items/{item_id}/approve", response_model=EditorialContentResponse)
def approve_editorial_item(item_id: str, principal: AdminPrincipal, db: DbSession):
    item = db.scalar(select(EditorialContent).where(EditorialContent.id == item_id).with_for_update())
    if item is None:
        raise HTTPException(status_code=404, detail="Editorial item not found")
    if item.created_by == principal.user.id:
        raise HTTPException(status_code=409, detail="A reviewer cannot approve their own submission")
    if item.status != "in_review":
        raise HTTPException(status_code=409, detail="Only content in review can be approved")
    _validate_source_for_publication(item.source_metadata or {})
    _validate_typed_content(item)
    old = item.status
    now = utc_now()
    item.status = "approved"
    item.reviewed_by = principal.user.id
    item.updated_by = principal.user.id
    item.updated_at = now
    item.published_at = now
    item.rejection_reason = None
    item.version += 1
    if _delivery_snapshot_size_bytes(item) > MAX_DELIVERY_PAYLOAD_BYTES:
        raise HTTPException(
            status_code=413,
            detail="Published content exceeds the 5 MiB device-delivery payload limit",
        )
    _audit(db, item, principal.user.id, "approved", old, "approved")
    _append_delivery_event(db, item, "publish")
    db.commit()
    return _content_response(item)


@editorial_router.post("/items/{item_id}/reject", response_model=EditorialContentResponse)
def reject_editorial_item(
    item_id: str,
    payload: EditorialRejectRequest,
    principal: AdminPrincipal,
    db: DbSession,
):
    item = db.scalar(select(EditorialContent).where(EditorialContent.id == item_id).with_for_update())
    if item is None:
        raise HTTPException(status_code=404, detail="Editorial item not found")
    if item.created_by == principal.user.id:
        raise HTTPException(status_code=409, detail="A reviewer cannot reject their own submission")
    if item.status != "in_review":
        raise HTTPException(status_code=409, detail="Only content in review can be rejected")
    old = item.status
    item.status = "rejected"
    item.reviewed_by = principal.user.id
    item.rejection_reason = payload.reason.strip()
    item.updated_by = principal.user.id
    item.updated_at = utc_now()
    item.version += 1
    _audit(db, item, principal.user.id, "rejected", old, "rejected", payload.reason.strip())
    db.commit()
    return _content_response(item)


def _public_source_metadata(metadata: dict) -> dict:
    source = metadata.get("source") if isinstance(metadata, dict) else None
    if not isinstance(source, dict):
        return {}
    allowed = {
        "source_name", "author", "edition", "locator", "rights_status",
        "rights_reference", "source_url", "license_url",
    }
    public_source = {
        key: value.strip()[:500]
        for key, value in source.items()
        if key in allowed and isinstance(value, str) and value.strip()
    }
    return {"source": public_source} if public_source else {}


@editorial_router.get("/catalog", response_model=list[PublicEditorialContentResponse])
def public_editorial_catalog(
    db: DbSession,
    content_type: EditorialType | None = None,
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0, le=100000),
):
    statement = select(EditorialContent).where(EditorialContent.status == "approved")
    if content_type is not None:
        statement = statement.where(EditorialContent.content_type == content_type.value)
    rows = db.scalars(statement.order_by(EditorialContent.published_at.desc()).offset(offset).limit(limit)).all()
    return [PublicEditorialContentResponse(
        id=item.id,
        content_type=item.content_type,
        content_key=item.content_key,
        title=item.title,
        body=item.body,
        source_metadata={"source": _safe_public_metadata(item)["source"]},
        content_metadata=_safe_public_metadata(item)["content_metadata"],
        version=item.version,
        published_at=item.published_at,
    ) for item in rows]


@editorial_router.post("/items/{item_id}/withdraw", response_model=EditorialContentResponse)
def withdraw_editorial_item(item_id: str, principal: AdminPrincipal, db: DbSession):
    item = db.scalar(select(EditorialContent).where(EditorialContent.id == item_id).with_for_update())
    if item is None:
        raise HTTPException(status_code=404, detail="Editorial item not found")
    if item.status != "approved":
        raise HTTPException(status_code=409, detail="Only published content can be withdrawn")
    previous = item.status
    item.status = "withdrawn"
    item.version += 1
    item.updated_by = principal.user.id
    item.updated_at = utc_now()
    _audit(db, item, principal.user.id, "withdrawn", previous, "withdrawn")
    _append_delivery_event(db, item, "withdraw")
    db.commit()
    return _content_response(item)


@editorial_router.get("/delivery/status", response_model=EditorialDeliveryStatus)
def editorial_delivery_status(db: DbSession):
    cursor = db.scalar(select(func.max(EditorialDeliveryEvent.id))) or 0
    return EditorialDeliveryStatus(
        server_cursor=int(cursor), page_limit=5,
        supported_content_types=["quran", "dua", "ziyarat", "library", "audio", "tasbih", "article"],
    )


@editorial_router.get("/delivery/changes", response_model=EditorialDeliveryPage)
def editorial_delivery_changes(
    db: DbSession,
    after_cursor: int = Query(default=0, ge=0),
    limit: int = Query(default=5, ge=1, le=5),
):
    rows = db.scalars(
        select(EditorialDeliveryEvent)
        .where(EditorialDeliveryEvent.id > after_cursor)
        .order_by(EditorialDeliveryEvent.id.asc())
        .limit(limit)
    ).all()
    server_cursor = int(db.scalar(select(func.max(EditorialDeliveryEvent.id))) or 0)
    changes = []
    for event in rows:
        payload = event.payload_json
        if payload is None and event.action == "publish":
            item = db.get(EditorialContent, event.content_id)
            if item is None:
                raise HTTPException(status_code=500, detail="Publication snapshot is unavailable")
            payload = _delivery_snapshot(item)
        if payload is None:
            payload = {"id": event.content_id, "content_type": event.content_type,
                       "content_key": event.content_key, "version": event.version}
        canonical = json.dumps(payload, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
        changes.append(EditorialDeliveryChange(
            cursor=event.id, content_id=event.content_id, content_type=event.content_type,
            content_key=event.content_key, action=event.action, version=event.version,
            payload=payload, sha256=hashlib.sha256(canonical.encode("utf-8")).hexdigest(),
            created_at=event.created_at,
        ))
    next_cursor = rows[-1].id if rows else after_cursor
    return EditorialDeliveryPage(
        changes=changes, next_cursor=next_cursor, server_cursor=server_cursor,
        has_more=next_cursor < server_cursor,
    )


@editorial_router.get("/items/{item_id}/audit", response_model=list[EditorialAuditResponse])
def editorial_audit(item_id: str, principal: EditorPrincipal, db: DbSession):
    item = db.get(EditorialContent, item_id)
    if item is None:
        raise HTTPException(status_code=404, detail="Editorial item not found")
    if principal.user.role != "admin" and item.created_by != principal.user.id:
        raise HTTPException(status_code=403, detail="Editors may inspect audit events for their own content")
    rows = db.scalars(select(EditorialAuditEvent).where(
        EditorialAuditEvent.content_id == item.id
    ).order_by(EditorialAuditEvent.created_at.asc())).all()
    return [{
        "id": row.id,
        "content_id": row.content_id,
        "actor_user_id": row.actor_user_id,
        "action": row.action,
        "from_status": row.from_status,
        "to_status": row.to_status,
        "note": row.note,
        "created_at": row.created_at,
    } for row in rows]
