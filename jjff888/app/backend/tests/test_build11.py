from __future__ import annotations

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import Settings, get_settings
from app.models import (
    AdminAuditEvent,
    EditorialContent,
    SyncRecord,
    User,
    UserSession,
)


def _set_role(client, email: str, role: str) -> str:
    with Session(client.app.state.db_engine) as db:
        user = db.scalar(select(User).where(User.email == email))
        assert user is not None
        user.role = role
        db.commit()
        return user.id


def _admin_and_editor(client):
    admin_tokens = client.post(
        "/api/v1/auth/register",
        json={"email": "admin-build11@example.org", "password": "correct horse battery"},
    ).json()
    editor_tokens = client.post(
        "/api/v1/auth/register",
        json={"email": "editor-build11@example.org", "password": "correct horse battery"},
    ).json()
    _set_role(client, "admin-build11@example.org", "admin")
    _set_role(client, "editor-build11@example.org", "editor")
    return admin_tokens, editor_tokens


def _headers(tokens):
    return {"Authorization": f"Bearer {tokens['access_token']}"}


def test_account_export_and_confirmed_deletion(client):
    tokens = client.post(
        "/api/v1/auth/register",
        json={"email": "privacy@example.org", "password": "correct horse battery"},
    ).json()
    headers = _headers(tokens)
    operation = {
        "operation_id": "b1e7f7ec-1ed9-4c0c-8d59-0b0198f9c841",
        "entity_type": "favorite",
        "record_id": "quran-shortcut",
        "action": "upsert",
        "base_version": 0,
        "payload": {
            "id": "quran-shortcut",
            "title": "القرآن الكريم",
            "category": "quran",
            "route": "/quran",
            "description": "اختصار",
        },
    }
    pushed = client.post("/api/v1/sync/push", headers=headers, json={"operations": [operation]})
    assert pushed.status_code == 200

    exported = client.get("/api/v1/account/export", headers=headers)
    assert exported.status_code == 200
    assert "attachment;" in exported.headers.get("content-disposition", "")
    document = exported.json()
    assert document["format"] == "khazaen-account-export"
    assert document["account"]["email"] == "privacy@example.org"
    assert document["synchronized_data"]["favorite"][0]["payload"]["title"] == "القرآن الكريم"
    serialized = exported.text.lower()
    assert "password_hash" not in serialized
    assert "refresh_token" not in serialized
    assert "access_token" not in serialized

    wrong_password = client.request(
        "DELETE", "/api/v1/account/me", headers=headers,
        json={"password": "wrong password value", "confirmation": "DELETE MY ACCOUNT"},
    )
    assert wrong_password.status_code == 401
    wrong_phrase = client.request(
        "DELETE", "/api/v1/account/me", headers=headers,
        json={"password": "correct horse battery", "confirmation": "delete"},
    )
    assert wrong_phrase.status_code == 422

    deleted = client.request(
        "DELETE", "/api/v1/account/me", headers=headers,
        json={"password": "correct horse battery", "confirmation": "DELETE MY ACCOUNT"},
    )
    assert deleted.status_code == 204
    assert client.get("/api/v1/auth/me", headers=headers).status_code == 401
    with Session(client.app.state.db_engine) as db:
        assert db.scalar(select(User).where(User.email == "privacy@example.org")) is None
        assert db.scalars(select(SyncRecord)).all() == []


def test_editorial_workflow_requires_roles_and_independent_approval(client):
    admin_tokens, editor_tokens = _admin_and_editor(client)
    normal_tokens = client.post(
        "/api/v1/auth/register",
        json={"email": "reader-build11@example.org", "password": "correct horse battery"},
    ).json()
    assert client.get("/api/v1/admin/users", headers=_headers(normal_tokens)).status_code == 403
    assert client.post(
        "/api/v1/editorial/items",
        headers=_headers(normal_tokens),
        json={"content_type": "dua", "content_key": "dua-test", "title": "عنوان", "body": "نص مراجعة"},
    ).status_code == 403

    source = {
        "source": {
            "source_name": "مرجع تجريبي للتحقق",
            "author": "مؤلف الاختبار",
            "edition": "الطبعة الاختبارية 1",
            "locator": "باب تجريبي، صفحة 1",
            "rights_status": "permission_granted",
            "rights_reference": "PERMISSION-TEST-0001",
            "source_url": "https://example.org/reference",
            "internal_note": "must not be public",
        },
        "content_metadata": {"categoryKey": "general"}
    }
    created = client.post(
        "/api/v1/editorial/items",
        headers=_headers(editor_tokens),
        json={
            "content_type": "dua",
            "content_key": "build11-dua-item",
            "title": "مادة اختبارية",
            "body": "هذا نص اصطناعي للاختبارات وليس دعاءً مأثوراً.",
            "source_metadata": source,
        },
    )
    assert created.status_code == 201, created.text
    item_id = created.json()["id"]
    assert created.json()["status"] == "draft"

    submitted = client.post(
        f"/api/v1/editorial/items/{item_id}/submit",
        headers=_headers(editor_tokens),
    )
    assert submitted.status_code == 200
    assert submitted.json()["status"] == "in_review"

    assert client.get("/api/v1/editorial/catalog").json() == []
    editor_approval = client.post(
        f"/api/v1/editorial/items/{item_id}/approve",
        headers=_headers(editor_tokens),
    )
    assert editor_approval.status_code == 403

    approved = client.post(
        f"/api/v1/editorial/items/{item_id}/approve",
        headers=_headers(admin_tokens),
    )
    assert approved.status_code == 200, approved.text
    assert approved.json()["status"] == "approved"
    catalog = client.get("/api/v1/editorial/catalog")
    assert catalog.status_code == 200
    assert len(catalog.json()) == 1
    assert catalog.json()[0]["id"] == item_id
    assert "created_by" not in catalog.json()[0]
    assert "reviewed_by" not in catalog.json()[0]
    assert "internal_note" not in catalog.json()[0]["source_metadata"].get("source", {})
    assert catalog.json()[0]["source_metadata"]["source"]["source_url"] == "https://example.org/reference"

    audit = client.get(
        f"/api/v1/editorial/items/{item_id}/audit",
        headers=_headers(admin_tokens),
    )
    assert audit.status_code == 200
    assert [event["action"] for event in audit.json()] == ["created", "submitted", "approved"]


def test_admin_role_changes_are_audited_and_last_admin_is_protected(client):
    admin_tokens, editor_tokens = _admin_and_editor(client)
    admin_id = client.get("/api/v1/auth/me", headers=_headers(admin_tokens)).json()["id"]
    editor_id = client.get("/api/v1/auth/me", headers=_headers(editor_tokens)).json()["id"]

    self_change = client.patch(
        f"/api/v1/admin/users/{admin_id}/role",
        headers=_headers(admin_tokens),
        json={"role": "user"},
    )
    assert self_change.status_code == 409

    promoted = client.patch(
        f"/api/v1/admin/users/{editor_id}/role",
        headers=_headers(admin_tokens),
        json={"role": "admin"},
    )
    assert promoted.status_code == 200
    assert promoted.json()["role"] == "admin"

    demoted = client.patch(
        f"/api/v1/admin/users/{editor_id}/role",
        headers=_headers(admin_tokens),
        json={"role": "editor"},
    )
    assert demoted.status_code == 200
    with Session(client.app.state.db_engine) as db:
        events = db.scalars(select(AdminAuditEvent).where(AdminAuditEvent.actor_user_id == admin_id)).all()
        assert len(events) == 2


def test_email_verification_and_password_reset_tokens_are_single_use(client, monkeypatch):
    captured: list[tuple[str, str]] = []
    monkeypatch.setattr(
        "app.auth.send_action_email",
        lambda settings, recipient, subject, token, purpose: captured.append((recipient, token, purpose)),
    )
    verification_settings = Settings(
        _env_file=None,
        app_env="test",
        database_url="sqlite+pysqlite:///:memory:",
        jwt_secret_key="test-only-secret-with-enough-entropy-0123456789",
        jwt_issuer="test-issuer",
        jwt_audience="test-audience",
        cors_origins="http://localhost",
        trusted_hosts="testserver,localhost",
        email_verification_required=True,
        smtp_host="mail.example.org",
        email_from_address="no-reply@example.org",
    )
    client.app.dependency_overrides[get_settings] = lambda: verification_settings

    registered = client.post(
        "/api/v1/auth/register",
        json={"email": "verify@example.org", "password": "correct horse battery"},
    )
    assert registered.status_code == 202
    assert registered.json()["status"] == "verification_required"
    blocked = client.post(
        "/api/v1/auth/login",
        json={"email": "verify@example.org", "password": "correct horse battery"},
    )
    assert blocked.status_code == 403

    token = captured[-1][1]
    verified = client.post("/api/v1/auth/verify-email", json={"token": token})
    assert verified.status_code == 200
    assert verified.json()["verified"] is True
    reused = client.post("/api/v1/auth/verify-email", json={"token": token})
    assert reused.status_code == 400
    allowed = client.post(
        "/api/v1/auth/login",
        json={"email": "verify@example.org", "password": "correct horse battery"},
    )
    assert allowed.status_code == 200

    forgot = client.post("/api/v1/auth/forgot-password", json={"email": "verify@example.org"})
    assert forgot.status_code == 202
    reset_token = captured[-1][1]
    reset = client.post(
        "/api/v1/auth/reset-password",
        json={"token": reset_token, "new_password": "a different strong password"},
    )
    assert reset.status_code == 200
    assert reset.json()["sessions_revoked"] is True
    old_password = client.post(
        "/api/v1/auth/login",
        json={"email": "verify@example.org", "password": "correct horse battery"},
    )
    assert old_password.status_code == 401
    new_password = client.post(
        "/api/v1/auth/login",
        json={"email": "verify@example.org", "password": "a different strong password"},
    )
    assert new_password.status_code == 200


def test_auth_rate_limit_returns_retry_after(client):
    for _ in range(8):
        response = client.post(
            "/api/v1/auth/login",
            json={"email": "nonexistent@example.org", "password": "incorrect password"},
        )
        assert response.status_code == 401
    limited = client.post(
        "/api/v1/auth/login",
        json={"email": "nonexistent@example.org", "password": "incorrect password"},
    )
    assert limited.status_code == 429
    assert int(limited.headers["retry-after"]) >= 1


def test_approved_editorial_content_requires_source_and_rights_metadata(client):
    admin_tokens, editor_tokens = _admin_and_editor(client)
    created = client.post(
        "/api/v1/editorial/items",
        headers=_headers(editor_tokens),
        json={
            "content_type": "article",
            "content_key": "missing-source",
            "title": "مادة بلا توثيق",
            "body": "محتوى اختباري",
            "source_metadata": {},
        },
    )
    item_id = created.json()["id"]
    assert client.post(f"/api/v1/editorial/items/{item_id}/submit", headers=_headers(editor_tokens)).status_code == 200
    denied = client.post(f"/api/v1/editorial/items/{item_id}/approve", headers=_headers(admin_tokens))
    assert denied.status_code == 422
    assert client.get("/api/v1/editorial/catalog").json() == []


def test_last_active_administrator_cannot_delete_own_account(client):
    admin_tokens, _ = _admin_and_editor(client)
    response = client.request(
        "DELETE",
        "/api/v1/account/me",
        headers=_headers(admin_tokens),
        json={"password": "correct horse battery", "confirmation": "DELETE MY ACCOUNT"},
    )
    assert response.status_code == 409
    assert "last active administrator" in response.json()["detail"]
    assert client.get("/api/v1/auth/me", headers=_headers(admin_tokens)).status_code == 200


def test_administrator_account_can_be_deleted_after_admin_handoff(client):
    admin_tokens, editor_tokens = _admin_and_editor(client)
    editor_id = client.get("/api/v1/auth/me", headers=_headers(editor_tokens)).json()["id"]
    promoted = client.patch(
        f"/api/v1/admin/users/{editor_id}/role",
        headers=_headers(admin_tokens),
        json={"role": "admin"},
    )
    assert promoted.status_code == 200
    deleted = client.request(
        "DELETE",
        "/api/v1/account/me",
        headers=_headers(admin_tokens),
        json={"password": "correct horse battery", "confirmation": "DELETE MY ACCOUNT"},
    )
    assert deleted.status_code == 204
    assert client.get("/api/v1/auth/me", headers=_headers(editor_tokens)).status_code == 200


def test_editorial_updates_require_expected_version_and_reject_stale_writes(client):
    _, editor_tokens = _admin_and_editor(client)
    headers = _headers(editor_tokens)
    created = client.post(
        "/api/v1/editorial/items",
        headers=headers,
        json={
            "content_type": "article",
            "content_key": "build11-versioned-item",
            "title": "مسودة",
            "body": "نص أول",
            "source_metadata": {},
        },
    )
    assert created.status_code == 201
    item_id = created.json()["id"]
    stale = client.patch(
        f"/api/v1/editorial/items/{item_id}",
        headers=headers,
        json={"expected_version": 7, "title": "تعديل قديم"},
    )
    assert stale.status_code == 409
    assert stale.headers["x-current-version"] == "1"

    updated = client.patch(
        f"/api/v1/editorial/items/{item_id}",
        headers=headers,
        json={"expected_version": 1, "title": "مسودة محدثة", "body": "نص ثان"},
    )
    assert updated.status_code == 200
    assert updated.json()["version"] == 2
    assert updated.json()["title"] == "مسودة محدثة"


def test_trusted_proxy_forwarded_for_is_used_only_for_trusted_peer():
    from starlette.requests import Request
    from app.main import _rate_limit_client_identity

    settings = Settings(
        _env_file=None,
        app_env="test",
        database_url="sqlite+pysqlite:///:memory:",
        jwt_secret_key="test-only-secret-with-enough-entropy-0123456789",
        jwt_issuer="test-issuer",
        jwt_audience="test-audience",
        cors_origins="http://localhost",
        trusted_hosts="testserver,localhost",
        trusted_proxy_cidrs="10.4.0.0/16,172.30.0.0/16",
        rate_limit_hmac_secret="test-rate-limit-secret-at-least-32-bytes-012345",
    )

    def request(peer: str, forwarded: str) -> Request:
        return Request({
            "type": "http",
            "http_version": "1.1",
            "method": "POST",
            "scheme": "http",
            "path": "/api/v1/auth/login",
            "raw_path": b"/api/v1/auth/login",
            "query_string": b"",
            "headers": [(b"x-forwarded-for", forwarded.encode("ascii"))],
            "client": (peer, 12345),
            "server": ("testserver", 80),
        })

    assert _rate_limit_client_identity(request("10.4.0.8", "203.0.113.7"), settings) == "203.0.113.7"
    assert _rate_limit_client_identity(
        request("10.4.0.8", "198.51.100.9, 172.30.0.5"), settings
    ) == "198.51.100.9"
    assert _rate_limit_client_identity(request("192.0.2.55", "203.0.113.7"), settings) == "192.0.2.55"


def test_bootstrap_cli_can_create_and_promote_admin_with_local_db(client, monkeypatch):
    from sqlalchemy.orm import sessionmaker
    from app import admin_cli

    _, existing_editor_tokens = _admin_and_editor(client)
    factory = sessionmaker(bind=client.app.state.db_engine, autoflush=False, expire_on_commit=False)
    monkeypatch.setattr(admin_cli, "SessionLocal", factory)

    created = admin_cli.create_admin("bootstrap@example.org", "a very long administrator passphrase")
    assert created == "created"
    with Session(client.app.state.db_engine) as db:
        user = db.scalar(select(User).where(User.email == "bootstrap@example.org"))
        assert user is not None and user.role == "admin" and user.email_verified_at is not None

    promoted = admin_cli.create_admin(
        "editor-build11@example.org",
        "a second long administrator passphrase",
        promote_existing=True,
    )
    assert promoted == "promoted"
    assert client.get("/api/v1/auth/me", headers=_headers(existing_editor_tokens)).status_code == 401
    with Session(client.app.state.db_engine) as db:
        existing = db.scalar(select(User).where(User.email == "editor-build11@example.org"))
        assert existing is not None and existing.role == "admin"
        from app.security import verify_password
        assert verify_password("a second long administrator passphrase", existing.password_hash)
        sessions = db.scalars(select(UserSession).where(UserSession.user_id == existing.id)).all()
        assert all(session.revoked_at is not None for session in sessions)
        event = db.scalar(select(AdminAuditEvent).where(
            AdminAuditEvent.target_user_id == existing.id,
            AdminAuditEvent.action == "admin_bootstrap_promoted",
        ))
        assert event is not None
