from __future__ import annotations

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
        rate_limit_hmac_secret="test-rate-limit-secret-at-least-32-bytes-012345",
    )
    app = create_app(settings_override=settings, engine_override=engine)
    with TestClient(app) as test_client:
        yield test_client
    engine.dispose()
