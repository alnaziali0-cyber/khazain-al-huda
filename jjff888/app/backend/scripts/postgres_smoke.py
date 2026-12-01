"""Run an isolated smoke test against a dedicated, already-migrated PostgreSQL database."""
from __future__ import annotations

import os
import sys
import uuid
from urllib.parse import urlsplit

from fastapi.testclient import TestClient
from sqlalchemy import inspect, select, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.config import Settings
from app.database import build_engine
from app.main import create_app
from app.models import SyncRecord, User

EXPECTED_REVISION = "0003_editorial_content_delivery"
REQUIRED_TABLES = {
    "users",
    "user_sessions",
    "user_sync_states",
    "sync_records",
    "sync_changes",
    "sync_operations",
    "account_action_tokens",
    "editorial_content",
    "editorial_audit_events",
    "editorial_delivery_events",
    "admin_audit_events",
    "rate_limit_buckets",
}


def main() -> int:
    database_url = os.environ.get("DATABASE_URL", "")
    parsed = urlsplit(database_url)
    if parsed.scheme != "postgresql+psycopg":
        print("DATABASE_URL must use postgresql+psycopg for this smoke test", file=sys.stderr)
        return 2

    engine = build_engine(database_url)
    try:
        with engine.connect() as connection:
            if connection.scalar(text("SELECT 1")) != 1:
                raise RuntimeError("PostgreSQL SELECT 1 failed")
            revision = connection.scalar(text("SELECT version_num FROM alembic_version"))
            if revision != EXPECTED_REVISION:
                raise RuntimeError(f"Unexpected Alembic head: {revision!r}")

        tables = set(inspect(engine).get_table_names())
        missing = sorted(REQUIRED_TABLES - tables)
        if missing:
            raise RuntimeError(f"PostgreSQL migration is missing tables: {missing}")

        settings = Settings(
            _env_file=None,
            app_env="test",
            database_url=database_url,
            jwt_secret_key="build13-postgres-smoke-only-signing-key-0000000000",
            jwt_issuer="build13-smoke",
            jwt_audience="build13-smoke-client",
            cors_origins="http://localhost",
            trusted_hosts="testserver,localhost",
            rate_limit_hmac_secret="build13-postgres-smoke-rate-limit-key-000000000000",
        )
        application = create_app(settings_override=settings, engine_override=engine)
        with TestClient(application) as client:
            live = client.get("/health/live")
            ready = client.get("/health/ready")
            if live.status_code != 200 or ready.status_code != 200:
                raise RuntimeError(
                    f"PostgreSQL health endpoints failed: live={live.status_code}, "
                    f"ready={ready.status_code}"
                )

        suffix = uuid.uuid4().hex
        email = f"build13-postgres-smoke-{suffix}@example.invalid"
        record_id = f"build13-smoke-{suffix}"
        with Session(engine, expire_on_commit=False) as session:
            user = User(email=email, password_hash="smoke-only-not-a-login-credential")
            session.add(user)
            session.commit()

            record = SyncRecord(
                user_id=user.id,
                entity_type="favorite",
                record_id=record_id,
                payload={"title": "اختبار ترميز PostgreSQL", "value": 13},
                version=1,
            )
            session.add(record)
            session.commit()

            stored = session.scalar(
                select(SyncRecord).where(
                    SyncRecord.user_id == user.id,
                    SyncRecord.entity_type == "favorite",
                    SyncRecord.record_id == record_id,
                )
            )
            if stored is None or stored.payload.get("title") != "اختبار ترميز PostgreSQL":
                raise RuntimeError("PostgreSQL JSON/Unicode round-trip failed")

            session.add(
                SyncRecord(
                    user_id=user.id,
                    entity_type="favorite",
                    record_id=record_id,
                    payload={"title": "duplicate"},
                    version=1,
                )
            )
            try:
                session.commit()
            except IntegrityError:
                session.rollback()
            else:
                raise RuntimeError("PostgreSQL uniqueness constraint did not reject duplicate sync row")

            user_id = user.id
            session.delete(user)
            session.commit()
            remaining = session.scalar(select(SyncRecord).where(SyncRecord.user_id == user_id))
            if remaining is not None:
                raise RuntimeError("PostgreSQL user cascade did not remove private sync rows")

        print(
            "PostgreSQL smoke passed: migrations, tables, health, JSON round-trip, "
            "uniqueness, cascade"
        )
        return 0
    finally:
        engine.dispose()


if __name__ == "__main__":
    raise SystemExit(main())
