from __future__ import annotations

import uuid

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.pool import StaticPool

from app.config import Settings
from app.main import create_app
from app.models import Base


@pytest.fixture()
def client():
    engine = create_engine(
        "sqlite+pysqlite:///:memory:",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )
    Base.metadata.create_all(engine)
    settings = Settings(
        _env_file=None,
        app_env="test",
        database_url="sqlite+pysqlite:///:memory:",
        jwt_secret_key="test-only-secret-with-enough-entropy-0123456789",
        jwt_issuer="test-issuer",
        jwt_audience="test-audience",
        cors_origins="http://localhost",
        trusted_hosts="testserver,localhost",
    )
    app = create_app(settings_override=settings, engine_override=engine)
    with TestClient(app) as test_client:
        yield test_client
    engine.dispose()


def register(client: TestClient, email: str = "user@example.org") -> dict:
    response = client.post(
        "/api/v1/auth/register",
        json={"email": email, "password": "correct horse battery"},
    )
    assert response.status_code == 201, response.text
    return response.json()


def auth_headers(tokens: dict) -> dict[str, str]:
    return {"Authorization": f"Bearer {tokens['access_token']}"}


def test_registration_login_and_profile(client: TestClient):
    tokens = register(client)
    profile = client.get("/api/v1/auth/me", headers=auth_headers(tokens))
    assert profile.status_code == 200
    assert profile.json()["email"] == "user@example.org"

    login = client.post(
        "/api/v1/auth/login",
        json={"email": "USER@example.org", "password": "correct horse battery"},
    )
    assert login.status_code == 200
    assert login.json()["refresh_token"] != tokens["refresh_token"]


def test_refresh_rotates_refresh_token_and_logout_revokes_access(client: TestClient):
    tokens = register(client)
    refreshed = client.post(
        "/api/v1/auth/refresh",
        json={"refresh_token": tokens["refresh_token"]},
    )
    assert refreshed.status_code == 200
    new_tokens = refreshed.json()
    assert new_tokens["refresh_token"] != tokens["refresh_token"]

    reuse = client.post(
        "/api/v1/auth/refresh",
        json={"refresh_token": tokens["refresh_token"]},
    )
    assert reuse.status_code == 401

    # Reuse detection revokes the whole session, including the refreshed access token.
    profile = client.get("/api/v1/auth/me", headers=auth_headers(new_tokens))
    assert profile.status_code == 401


def test_sync_push_pull_idempotency_and_conflict(client: TestClient):
    tokens = register(client)
    headers = auth_headers(tokens)
    operation_id = str(uuid.uuid4())
    operation = {
        "operation_id": operation_id,
        "entity_type": "favorite",
        "record_id": "quran-home",
        "action": "upsert",
        "base_version": 0,
        "payload": {
            "id": "quran-home",
            "title": "القرآن الكريم",
            "category": "quran",
            "route": "/quran",
            "description": "الانتقال إلى المصحف",
        },
    }
    pushed = client.post("/api/v1/sync/push", headers=headers, json={"operations": [operation]})
    assert pushed.status_code == 200, pushed.text
    first_result = pushed.json()["results"][0]
    assert first_result["status"] == "applied"
    assert first_result["version"] == 1

    # A retry with the same operation ID returns the original result, not a duplicate event.
    replay = client.post("/api/v1/sync/push", headers=headers, json={"operations": [operation]})
    assert replay.status_code == 200
    assert replay.json()["results"][0] == first_result

    stale = dict(operation)
    stale["operation_id"] = str(uuid.uuid4())
    stale["payload"] = {**operation["payload"], "title": "تعديل من جهاز آخر"}
    conflict = client.post("/api/v1/sync/push", headers=headers, json={"operations": [stale]})
    assert conflict.status_code == 200
    assert conflict.json()["results"][0]["status"] == "conflict"
    assert conflict.json()["results"][0]["server_payload"]["title"] == "القرآن الكريم"

    changes = client.get("/api/v1/sync/changes?cursor=0&limit=10", headers=headers)
    assert changes.status_code == 200
    assert len(changes.json()["changes"]) == 1
    assert changes.json()["changes"][0]["record_id"] == "quran-home"
    assert changes.json()["next_cursor"] == 1


def test_sync_supports_progress_bookmarks_tasbih_and_paginates(client: TestClient):
    tokens = register(client)
    headers = auth_headers(tokens)
    operations = [
        {
            "operation_id": str(uuid.uuid4()),
            "entity_type": "reading_progress",
            "record_id": "quran::surah:2",
            "action": "upsert",
            "base_version": 0,
            "payload": {"scope": "quran", "targetId": "surah:2", "position": 8, "totalUnits": 286},
        },
        {
            "operation_id": str(uuid.uuid4()),
            "entity_type": "reading_bookmark",
            "record_id": "bookmark-quran-2-8",
            "action": "upsert",
            "base_version": 0,
            "payload": {
                "id": "bookmark-quran-2-8",
                "targetType": "quran_ayah",
                "targetId": "2:8",
                "title": "علامة آية",
                "subtitle": None,
                "position": 8,
            },
        },
        {
            "operation_id": str(uuid.uuid4()),
            "entity_type": "tasbih_state",
            "record_id": "main",
            "action": "upsert",
            "base_version": 0,
            "payload": {"count": 47},
        },
    ]
    pushed = client.post("/api/v1/sync/push", headers=headers, json={"operations": operations})
    assert pushed.status_code == 200, pushed.text
    assert [item["status"] for item in pushed.json()["results"]] == ["applied"] * 3

    legacy_surah_bookmark = {
        "operation_id": str(uuid.uuid4()),
        "entity_type": "reading_bookmark",
        "record_id": "quran-surah-1",
        "action": "upsert",
        "base_version": 0,
        "payload": {
            "id": "quran-surah-1", "targetType": "quran_surah", "targetId": "1",
            "title": "الفاتحة", "subtitle": None, "position": 0,
        },
    }
    legacy_response = client.post(
        "/api/v1/sync/push", headers=headers, json={"operations": [legacy_surah_bookmark]}
    )
    assert legacy_response.status_code == 200, legacy_response.text
    assert legacy_response.json()["results"][0]["status"] == "applied"

    first_page = client.get("/api/v1/sync/changes?cursor=0&limit=2", headers=headers)
    assert first_page.status_code == 200
    page_one = first_page.json()
    assert len(page_one["changes"]) == 2
    assert page_one["has_more"] is True

    second_page = client.get(
        f"/api/v1/sync/changes?cursor={page_one['next_cursor']}&limit=2",
        headers=headers,
    )
    assert second_page.status_code == 200
    page_two = second_page.json()
    assert len(page_two["changes"]) == 2
    assert page_two["has_more"] is False
    assert [item["entity_type"] for item in page_two["changes"]] == [
        "tasbih_state", "reading_bookmark"
    ]
    assert page_two["changes"][1]["payload"]["targetType"] == "quran_surah"


def test_sync_rejects_mismatched_progress_key_and_unsafe_favorite_path(client: TestClient):
    tokens = register(client)
    headers = auth_headers(tokens)
    invalid_ops = [
        {
            "operation_id": str(uuid.uuid4()),
            "entity_type": "reading_progress",
            "record_id": "quran::surah:3",
            "action": "upsert",
            "base_version": 0,
            "payload": {"scope": "quran", "targetId": "surah:4", "position": 1, "totalUnits": 10},
        },
        {
            "operation_id": str(uuid.uuid4()),
            "entity_type": "favorite",
            "record_id": "bad-route",
            "action": "upsert",
            "base_version": 0,
            "payload": {
                "id": "bad-route", "title": "خيار", "category": "quran",
                "route": "/../external", "description": "",
            },
        },
    ]
    for operation in invalid_ops:
        response = client.post("/api/v1/sync/push", headers=headers, json={"operations": [operation]})
        assert response.status_code == 422


def test_production_configuration_fails_closed_on_insecure_values():
    with pytest.raises(ValueError):
        Settings(
            _env_file=None,
            app_env="production",
            database_url="sqlite:///./not-for-production.db",
            jwt_secret_key="CHANGE_ME",
            cors_origins="*",
            trusted_hosts="*",
        )

    valid = Settings(
        _env_file=None,
        app_env="production",
        database_url="postgresql+psycopg://app:strong-password@db:5432/khazaen",
        jwt_secret_key="unique-prod-signing-secret-with-at-least-32-bytes",
        cors_origins="https://app.example.org",
        trusted_hosts="api.example.org",
        trusted_proxy_cidrs="127.0.0.1/32",
        rate_limit_enabled=True,
        email_verification_required=True,
        smtp_host="smtp.example.org",
        email_from_address="no-reply@example.org",
        smtp_starttls=True,
        rate_limit_hmac_secret="production-rate-limit-secret-at-least-32-bytes-abcdef",
    )
    assert valid.cors_origin_list == ["https://app.example.org"]
    assert valid.trusted_host_list == ["api.example.org"]

    with pytest.raises(ValueError, match="TRUSTED_PROXY_CIDRS"):
        Settings(
            _env_file=None,
            app_env="production",
            database_url="postgresql+psycopg://app:strong-password@db:5432/khazaen",
            jwt_secret_key="unique-prod-signing-secret-with-at-least-32-bytes",
            cors_origins="https://app.example.org",
            trusted_hosts="api.example.org",
            email_verification_required=True,
            smtp_host="smtp.example.org",
            email_from_address="no-reply@example.org",
            smtp_starttls=True,
            rate_limit_hmac_secret="production-rate-limit-secret-at-least-32-bytes-abcdef",
        )


def test_sync_is_user_scoped_and_rejects_external_favorite_route(client: TestClient):
    user_one = register(client, "one@example.org")
    user_two = register(client, "two@example.org")
    private_operation = {
        "operation_id": str(uuid.uuid4()),
        "entity_type": "favorite",
        "record_id": "private-favorite",
        "action": "upsert",
        "base_version": 0,
        "payload": {
            "id": "private-favorite",
            "title": "مفضلة خاصة",
            "category": "quran",
            "route": "/quran",
            "description": "",
        },
    }
    saved = client.post(
        "/api/v1/sync/push",
        headers=auth_headers(user_one),
        json={"operations": [private_operation]},
    )
    assert saved.status_code == 200
    other_user_pull = client.get("/api/v1/sync/changes", headers=auth_headers(user_two))
    assert other_user_pull.status_code == 200
    assert other_user_pull.json()["changes"] == []

    op = {
        "operation_id": str(uuid.uuid4()),
        "entity_type": "favorite",
        "record_id": "external-route",
        "action": "upsert",
        "base_version": 0,
        "payload": {
            "id": "external-route",
            "title": "Invalid",
            "category": "other",
            "route": "https://example.org",
            "description": "",
        },
    }
    bad = client.post("/api/v1/sync/push", headers=auth_headers(user_one), json={"operations": [op]})
    assert bad.status_code == 422

    pull = client.get("/api/v1/sync/changes", headers=auth_headers(user_two))
    assert pull.status_code == 200
    assert pull.json()["changes"] == []


def test_sync_rejects_unknown_fields_and_future_cursor(client: TestClient):
    tokens = register(client)
    malformed = client.post(
        "/api/v1/sync/push",
        headers=auth_headers(tokens),
        json={"operations": [{"operation_id": str(uuid.uuid4()), "entity_type": "unknown", "record_id": "x", "action": "upsert", "base_version": 0, "payload": {}}]},
    )
    assert malformed.status_code == 422
    future = client.get("/api/v1/sync/changes?cursor=999", headers=auth_headers(tokens))
    assert future.status_code == 400


def test_logout_invalidates_current_session(client: TestClient):
    tokens = register(client)
    result = client.post("/api/v1/auth/logout", headers=auth_headers(tokens))
    assert result.status_code == 204
    assert client.get("/api/v1/auth/me", headers=auth_headers(tokens)).status_code == 401



def test_sync_deletes_create_versioned_tombstones(client: TestClient):
    tokens = register(client)
    headers = auth_headers(tokens)
    upsert = {
        "operation_id": str(uuid.uuid4()),
        "entity_type": "favorite",
        "record_id": "delete-me",
        "action": "upsert",
        "base_version": 0,
        "payload": {
            "id": "delete-me", "title": "مفضلة مؤقتة", "category": "quran",
            "route": "/quran", "description": "",
        },
    }
    created = client.post("/api/v1/sync/push", headers=headers, json={"operations": [upsert]})
    assert created.status_code == 200
    assert created.json()["results"][0]["version"] == 1

    deletion = {
        "operation_id": str(uuid.uuid4()),
        "entity_type": "favorite",
        "record_id": "delete-me",
        "action": "delete",
        "base_version": 1,
        "payload": None,
    }
    deleted = client.post("/api/v1/sync/push", headers=headers, json={"operations": [deletion]})
    assert deleted.status_code == 200
    assert deleted.json()["results"][0]["status"] == "applied"
    assert deleted.json()["results"][0]["version"] == 2

    changes = client.get("/api/v1/sync/changes?cursor=0&limit=10", headers=headers)
    assert changes.status_code == 200
    delete_event = changes.json()["changes"][-1]
    assert delete_event["action"] == "delete"
    assert delete_event["record_id"] == "delete-me"
    assert delete_event["version"] == 2


def test_logout_all_revokes_all_device_sessions(client: TestClient):
    first_session = register(client, "multi-device@example.org")
    second_login = client.post(
        "/api/v1/auth/login",
        json={"email": "multi-device@example.org", "password": "correct horse battery"},
    )
    assert second_login.status_code == 200
    second_session = second_login.json()

    revoked = client.post("/api/v1/auth/logout-all", headers=auth_headers(first_session))
    assert revoked.status_code == 204
    assert client.get("/api/v1/auth/me", headers=auth_headers(first_session)).status_code == 401
    assert client.get("/api/v1/auth/me", headers=auth_headers(second_session)).status_code == 401
