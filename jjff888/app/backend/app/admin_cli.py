from __future__ import annotations

import argparse
import getpass
import sys

from sqlalchemy import select, update

from app.database import SessionLocal
from app.models import AdminAuditEvent, User, UserSession, UserSyncState, utc_now
from app.security import hash_password


def create_admin(email: str, password: str, *, promote_existing: bool = False) -> str:
    normalized_email = email.strip().lower()
    if len(normalized_email) > 254 or "@" not in normalized_email or "." not in normalized_email.rsplit("@", 1)[-1]:
        raise ValueError("A valid administrator email address is required")
    if len(password) < 14:
        raise ValueError("Admin password must contain at least 14 characters")

    with SessionLocal() as db:
        existing = db.scalar(select(User).where(User.email == normalized_email).with_for_update())
        now = utc_now()
        if existing is not None:
            if not promote_existing:
                raise ValueError(
                    "This email already exists. Re-run with --promote-existing and confirm the exact email."
                )
            if not existing.is_active:
                raise ValueError("The existing account is disabled; reactivate it through an authorized recovery process first")
            existing.role = "admin"
            existing.password_hash = hash_password(password)
            existing.email_verified_at = existing.email_verified_at or now
            if db.get(UserSyncState, existing.id) is None:
                db.add(UserSyncState(user_id=existing.id, revision=0))
            db.execute(update(UserSession).where(
                UserSession.user_id == existing.id,
                UserSession.revoked_at.is_(None),
            ).values(revoked_at=now))
            actor_id = existing.id
            target_id = existing.id
            action = "admin_bootstrap_promoted"
            details = {"source": "local_cli", "sessions_revoked": True}
            result = "promoted"
        else:
            user = User(
                email=normalized_email,
                password_hash=hash_password(password),
                role="admin",
                is_active=True,
                email_verified_at=now,
            )
            db.add(user)
            db.flush()
            db.add(UserSyncState(user_id=user.id, revision=0))
            actor_id = user.id
            target_id = user.id
            action = "admin_bootstrap_created"
            details = {"source": "local_cli"}
            result = "created"

        db.add(AdminAuditEvent(
            actor_user_id=actor_id,
            target_user_id=target_id,
            action=action,
            details=details,
        ))
        db.commit()
        return result


def main() -> int:
    parser = argparse.ArgumentParser(description="Create the initial Khazaen Al-Huda administrator")
    parser.add_argument("--email", required=True)
    parser.add_argument(
        "--promote-existing",
        action="store_true",
        help="Promote an existing active account and reset its password (local server access required)",
    )
    args = parser.parse_args()
    if args.promote_existing:
        confirmation = input("Type the exact email address to confirm promotion: ").strip().lower()
        if confirmation != args.email.strip().lower():
            print("Email confirmation did not match", file=sys.stderr)
            return 2
    password = getpass.getpass("New administrator password (14+ characters): ")
    confirmation = getpass.getpass("Confirm password: ")
    if password != confirmation:
        print("Passwords do not match", file=sys.stderr)
        return 2
    try:
        result = create_admin(args.email, password, promote_existing=args.promote_existing)
    except Exception as exc:
        print(f"Could not create administrator: {exc}", file=sys.stderr)
        return 1
    print(f"Administrator account {result} for {args.email.strip().lower()}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
