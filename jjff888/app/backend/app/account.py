from __future__ import annotations

from datetime import timezone

from fastapi import APIRouter, HTTPException, Response, status
from sqlalchemy import delete, select, update

from app.dependencies import CurrentPrincipal, DbSession
from app.models import (
    AccountActionToken,
    AdminAuditEvent,
    EditorialAuditEvent,
    EditorialContent,
    SyncChange,
    SyncOperation,
    SyncRecord,
    User,
    UserSession,
    UserSyncState,
    utc_now,
)
from app.schemas import AccountDeletionRequest
from app.security import verify_password

router = APIRouter(prefix="/account", tags=["account privacy"])
DELETION_CONFIRMATION = "DELETE MY ACCOUNT"
EXPORTABLE_ENTITIES = {"favorite", "reading_progress", "reading_bookmark", "tasbih_state"}


@router.get("/export")
def export_account(principal: CurrentPrincipal, db: DbSession):
    user = principal.user
    records = db.scalars(
        select(SyncRecord)
        .where(SyncRecord.user_id == user.id, SyncRecord.entity_type.in_(EXPORTABLE_ENTITIES))
        .order_by(SyncRecord.entity_type.asc(), SyncRecord.record_id.asc())
    ).all()
    data: dict[str, list[dict]] = {entity: [] for entity in sorted(EXPORTABLE_ENTITIES)}
    for row in records:
        data[row.entity_type].append({
            "record_id": row.record_id,
            "payload": row.payload,
            "version": row.version,
            "deleted": row.deleted_at is not None,
            "updated_at": row.updated_at.astimezone(timezone.utc).isoformat(),
        })

    export_payload = {
        "format": "khazaen-account-export",
        "format_version": 1,
        "exported_at": utc_now().isoformat(),
        "account": {
            "id": user.id,
            "email": user.email,
            "role": user.role,
            "email_verified": user.email_verified_at is not None,
            "created_at": user.created_at.isoformat(),
        },
        "synchronized_data": data,
        "exclusions": [
            "password hashes and credentials",
            "access and refresh tokens",
            "server session identifiers",
            "religious source text and downloaded media",
            "location and device sensor data",
        ],
    }
    import json
    body = json.dumps(export_payload, ensure_ascii=False, separators=(",", ":"))
    filename = f"khazaen-account-export-{user.id[:8]}.json"
    return Response(
        content=body,
        media_type="application/json; charset=utf-8",
        headers={
            "Content-Disposition": f'attachment; filename="{filename}"',
            "Cache-Control": "no-store",
            "Pragma": "no-cache",
        },
    )


@router.delete("/me", status_code=status.HTTP_204_NO_CONTENT)
def delete_account(payload: AccountDeletionRequest, principal: CurrentPrincipal, db: DbSession):
    user = principal.user
    if payload.confirmation != DELETION_CONFIRMATION:
        raise HTTPException(status_code=422, detail=f'Type exactly "{DELETION_CONFIRMATION}" to confirm')
    if not verify_password(payload.password, user.password_hash):
        raise HTTPException(status_code=401, detail="Password confirmation failed")

    if user.role == "admin" and user.is_active:
        active_admins = db.scalars(
            select(User).where(User.role == "admin", User.is_active.is_(True))
            .order_by(User.id).with_for_update()
        ).all()
        if len(active_admins) <= 1:
            raise HTTPException(
                status_code=409,
                detail="The last active administrator cannot delete their account; transfer administration first.",
            )

    # Preserve editorial accountability while removing the deleted user's direct identifiers.
    db.execute(update(EditorialContent).where(EditorialContent.created_by == user.id).values(created_by=None))
    db.execute(update(EditorialContent).where(EditorialContent.updated_by == user.id).values(updated_by=None))
    db.execute(update(EditorialContent).where(EditorialContent.reviewed_by == user.id).values(reviewed_by=None))
    db.execute(update(AdminAuditEvent).where(AdminAuditEvent.actor_user_id == user.id).values(actor_user_id="deleted-account"))
    db.execute(update(AdminAuditEvent).where(AdminAuditEvent.target_user_id == user.id).values(target_user_id="deleted-account"))
    db.execute(
        update(EditorialAuditEvent)
        .where(EditorialAuditEvent.actor_user_id == user.id)
        .values(actor_user_id="deleted-account")
    )

    # Explicit child cleanup keeps deletion reliable even on SQLite installations
    # where foreign-key enforcement was not enabled for the connection.
    db.execute(delete(AccountActionToken).where(AccountActionToken.user_id == user.id))
    db.execute(delete(UserSession).where(UserSession.user_id == user.id))
    db.execute(delete(UserSyncState).where(UserSyncState.user_id == user.id))
    db.execute(delete(SyncChange).where(SyncChange.user_id == user.id))
    db.execute(delete(SyncOperation).where(SyncOperation.user_id == user.id))
    db.execute(delete(SyncRecord).where(SyncRecord.user_id == user.id))
    db.delete(user)
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)

