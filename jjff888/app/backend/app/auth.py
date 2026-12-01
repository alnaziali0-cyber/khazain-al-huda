from __future__ import annotations

import hashlib
import hmac
import logging
import secrets
from datetime import timedelta
from uuid import uuid4

from fastapi import APIRouter, HTTPException, status
from fastapi.responses import JSONResponse
from sqlalchemy import select, update
from sqlalchemy.exc import IntegrityError

from app.config import Settings
from app.dependencies import AppSettings, CurrentPrincipal, DbSession
from app.email_delivery import send_action_email
from app.models import AccountActionToken, User, UserSession, UserSyncState
from app.schemas import (
    EmailRequest,
    EmailTokenRequest,
    LoginRequest,
    PasswordResetRequest,
    RefreshRequest,
    RegisterRequest,
    TokenResponse,
    UserResponse,
)
from app.security import (
    hash_password,
    hash_refresh_token,
    issue_access_token,
    issue_refresh_token,
    utc_now,
    verify_password,
)

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/auth", tags=["authentication"])
_DUMMY_PASSWORD_HASH = hash_password("non-existent-account-dummy-password")


def _new_session(db, user: User, settings: Settings) -> TokenResponse:
    session_id = str(uuid4())
    refresh_token = issue_refresh_token(session_id)
    now = utc_now()
    session = UserSession(
        id=session_id,
        user_id=user.id,
        refresh_token_hash=hash_refresh_token(refresh_token),
        created_at=now,
        last_used_at=now,
        expires_at=now + timedelta(days=settings.refresh_token_days),
    )
    access_token, expires_in = issue_access_token(user.id, session_id, settings)
    db.add(session)
    return TokenResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        expires_in=expires_in,
        user_id=user.id,
        email=user.email,
        role=user.role,
        email_verified=user.email_verified_at is not None,
    )


def _token_hash(token: str) -> str:
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def _aware(value):
    if value is not None and value.tzinfo is None:
        return value.replace(tzinfo=utc_now().tzinfo)
    return value


def _create_action_token(db, user: User, purpose: str, lifetime_minutes: int) -> str:
    now = utc_now()
    db.query(AccountActionToken).filter(
        AccountActionToken.user_id == user.id,
        AccountActionToken.purpose == purpose,
        AccountActionToken.consumed_at.is_(None),
    ).update({AccountActionToken.consumed_at: now}, synchronize_session=False)
    raw_token = secrets.token_urlsafe(40)
    db.add(AccountActionToken(
        user_id=user.id,
        purpose=purpose,
        token_hash=_token_hash(raw_token),
        created_at=now,
        expires_at=now + timedelta(minutes=lifetime_minutes),
    ))
    return raw_token


def _send_action(settings: Settings, user: User, token: str, purpose: str) -> None:
    if purpose == "verify_email":
        subject = "Verify your Khazaen Al-Huda account"
    else:
        subject = "Reset your Khazaen Al-Huda password"
    send_action_email(settings, user.email, subject, token, purpose)


def _find_valid_action_token(db, token: str, purpose: str) -> AccountActionToken | None:
    row = db.scalar(select(AccountActionToken).where(
        AccountActionToken.token_hash == _token_hash(token),
        AccountActionToken.purpose == purpose,
        AccountActionToken.consumed_at.is_(None),
    ).with_for_update())
    if row is None or _aware(row.expires_at) <= utc_now():
        return None
    return row


@router.post("/register", status_code=status.HTTP_201_CREATED)
def register(payload: RegisterRequest, db: DbSession, settings: AppSettings):
    existing = db.scalar(select(User).where(User.email == payload.email))
    if existing is not None:
        raise HTTPException(status_code=409, detail="An account with this email already exists")
    user = User(email=payload.email, password_hash=hash_password(payload.password), role="user")
    db.add(user)
    db.flush()
    db.add(UserSyncState(user_id=user.id, revision=0))

    if settings.email_verification_required:
        token = _create_action_token(db, user, "verify_email", settings.verification_token_minutes)
        try:
            db.commit()
        except IntegrityError:
            db.rollback()
            raise HTTPException(status_code=409, detail="An account with this email already exists")
        try:
            _send_action(settings, user, token, "verify_email")
        except Exception:
            logger.exception("Verification email delivery failed for a newly registered account")
            raise HTTPException(status_code=503, detail="Account created; verification email delivery is temporarily unavailable. Request a new code.")
        return JSONResponse(
            status_code=status.HTTP_202_ACCEPTED,
            content={"status": "verification_required", "email": user.email},
        )

    response = _new_session(db, user, settings)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(status_code=409, detail="An account with this email already exists")
    return response


@router.post("/login", response_model=TokenResponse)
def login(payload: LoginRequest, db: DbSession, settings: AppSettings):
    user = db.scalar(select(User).where(User.email == payload.email))
    password_hash = user.password_hash if user is not None else _DUMMY_PASSWORD_HASH
    password_valid = verify_password(payload.password, password_hash)
    if user is None or not password_valid:
        raise HTTPException(status_code=401, detail="Email or password is incorrect", headers={"WWW-Authenticate": "Bearer"})
    if not user.is_active:
        raise HTTPException(status_code=403, detail="This account is disabled")
    if settings.email_verification_required and user.email_verified_at is None:
        raise HTTPException(status_code=403, detail="Verify your email address before signing in")
    response = _new_session(db, user, settings)
    db.commit()
    return response


@router.post("/verify-email")
def verify_email(payload: EmailTokenRequest, db: DbSession):
    action = _find_valid_action_token(db, payload.token, "verify_email")
    if action is None:
        raise HTTPException(status_code=400, detail="Verification code is invalid or expired")
    user = db.get(User, action.user_id)
    if user is None or not user.is_active:
        raise HTTPException(status_code=400, detail="Verification code is invalid or expired")
    now = utc_now()
    user.email_verified_at = now
    action.consumed_at = now
    db.query(AccountActionToken).filter(
        AccountActionToken.user_id == user.id,
        AccountActionToken.purpose == "verify_email",
        AccountActionToken.consumed_at.is_(None),
        AccountActionToken.id != action.id,
    ).update({AccountActionToken.consumed_at: now}, synchronize_session=False)
    db.commit()
    return {"verified": True}


@router.post("/resend-verification", status_code=202)
def resend_verification(payload: EmailRequest, db: DbSession, settings: AppSettings):
    user = db.scalar(select(User).where(User.email == payload.email))
    if settings.email_verification_required and user is not None and user.is_active and user.email_verified_at is None:
        token = _create_action_token(db, user, "verify_email", settings.verification_token_minutes)
        db.commit()
        try:
            _send_action(settings, user, token, "verify_email")
        except Exception:
            logger.exception("Verification resend failed")
    return {"message": "If the account requires verification, a code will be sent shortly."}


@router.post("/forgot-password", status_code=202)
def forgot_password(payload: EmailRequest, db: DbSession, settings: AppSettings):
    user = db.scalar(select(User).where(User.email == payload.email, User.is_active.is_(True)))
    if user is not None:
        token = _create_action_token(db, user, "password_reset", settings.password_reset_token_minutes)
        db.commit()
        try:
            _send_action(settings, user, token, "password_reset")
        except Exception:
            logger.exception("Password reset email delivery failed")
    return {"message": "If an active account matches this address, reset instructions will be sent."}


@router.post("/reset-password")
def reset_password(payload: PasswordResetRequest, db: DbSession):
    action = _find_valid_action_token(db, payload.token, "password_reset")
    if action is None:
        raise HTTPException(status_code=400, detail="Password reset code is invalid or expired")
    user = db.get(User, action.user_id)
    if user is None or not user.is_active:
        raise HTTPException(status_code=400, detail="Password reset code is invalid or expired")
    now = utc_now()
    user.password_hash = hash_password(payload.new_password)
    action.consumed_at = now
    db.query(AccountActionToken).filter(
        AccountActionToken.user_id == user.id,
        AccountActionToken.purpose == "password_reset",
        AccountActionToken.consumed_at.is_(None),
        AccountActionToken.id != action.id,
    ).update({AccountActionToken.consumed_at: now}, synchronize_session=False)
    db.execute(
        update(UserSession).where(UserSession.user_id == user.id, UserSession.revoked_at.is_(None)).values(revoked_at=now)
    )
    db.commit()
    return {"password_reset": True, "sessions_revoked": True}


@router.post("/refresh", response_model=TokenResponse)
def refresh(payload: RefreshRequest, db: DbSession, settings: AppSettings):
    try:
        session_id, _ = payload.refresh_token.split(".", 1)
    except ValueError:
        raise HTTPException(status_code=401, detail="Invalid refresh token")
    session = db.scalar(select(UserSession).where(UserSession.id == session_id).with_for_update())
    now = utc_now()
    expires_at = _aware(session.expires_at) if session is not None else None
    if session is None or session.revoked_at is not None or expires_at is None or expires_at <= now:
        raise HTTPException(status_code=401, detail="Refresh session expired or revoked")
    if not hmac.compare_digest(session.refresh_token_hash, hash_refresh_token(payload.refresh_token)):
        session.revoked_at = now
        db.commit()
        raise HTTPException(status_code=401, detail="Refresh token reuse detected; session revoked")
    user = db.get(User, session.user_id)
    if user is None or not user.is_active or (settings.email_verification_required and user.email_verified_at is None):
        session.revoked_at = now
        db.commit()
        raise HTTPException(status_code=401, detail="Account is unavailable")
    new_refresh = issue_refresh_token(session.id)
    session.refresh_token_hash = hash_refresh_token(new_refresh)
    session.last_used_at = now
    session.expires_at = now + timedelta(days=settings.refresh_token_days)
    access_token, expires_in = issue_access_token(user.id, session.id, settings)
    db.commit()
    return TokenResponse(
        access_token=access_token,
        refresh_token=new_refresh,
        expires_in=expires_in,
        user_id=user.id,
        email=user.email,
        role=user.role,
        email_verified=user.email_verified_at is not None,
    )


@router.post("/logout", status_code=204)
def logout(principal: CurrentPrincipal, db: DbSession):
    session = db.get(UserSession, principal.session_id)
    if session is not None and session.revoked_at is None:
        session.revoked_at = utc_now()
        db.commit()


@router.post("/logout-all", status_code=204)
def logout_all(principal: CurrentPrincipal, db: DbSession):
    db.execute(
        update(UserSession).where(UserSession.user_id == principal.user.id, UserSession.revoked_at.is_(None)).values(revoked_at=utc_now())
    )
    db.commit()


@router.get("/me", response_model=UserResponse)
def me(principal: CurrentPrincipal):
    user = principal.user
    return UserResponse(
        id=user.id,
        email=user.email,
        role=user.role,
        email_verified=user.email_verified_at is not None,
        created_at=user.created_at,
    )
