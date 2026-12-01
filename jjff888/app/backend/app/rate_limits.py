from __future__ import annotations

import hashlib
import hmac
from datetime import timedelta

from sqlalchemy import case
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.engine import Engine

from app.config import Settings
from app.models import RateLimitBucket, utc_now


def consume_rate_limit(
    engine: Engine,
    settings: Settings,
    identity: str,
    category: str,
    *,
    limit: int,
    window_seconds: int,
) -> tuple[bool, int]:
    """Atomically consume a database-backed fixed-window bucket.

    The stored key is an HMAC, not a raw IP address or e-mail address. PostgreSQL
    and SQLite use atomic UPSERT .. RETURNING so concurrent workers share limits.
    """
    if not settings.rate_limit_enabled:
        return True, 0
    table = RateLimitBucket.__table__
    now = utc_now()
    cutoff = now - timedelta(seconds=window_seconds)
    raw = f"{category}\0{identity}".encode("utf-8", errors="replace")
    bucket_key = hmac.new(settings.rate_limit_hmac_secret.encode("utf-8"), raw, hashlib.sha256).hexdigest()

    dialect = engine.dialect.name
    if dialect == "sqlite":
        statement = sqlite_insert(table)
    elif dialect == "postgresql":
        statement = pg_insert(table)
    else:
        # Fail closed rather than silently disabling authentication throttling
        # on an unsupported production database dialect.
        raise RuntimeError(f"Rate limiting is not implemented for database dialect: {dialect}")

    statement = statement.values(key=bucket_key, window_started_at=now, count=1)
    statement = statement.on_conflict_do_update(
        index_elements=[table.c.key],
        set_={
            "window_started_at": case(
                (table.c.window_started_at <= cutoff, now),
                else_=table.c.window_started_at,
            ),
            "count": case(
                (table.c.window_started_at <= cutoff, 1),
                (table.c.count < limit + 1, table.c.count + 1),
                else_=limit + 1,
            ),
        },
    ).returning(table.c.count, table.c.window_started_at)

    with engine.begin() as connection:
        row = connection.execute(statement).one()

    count, window_started = int(row[0]), row[1]
    if window_started.tzinfo is None:
        window_started = window_started.replace(tzinfo=now.tzinfo)
    retry_after = max(1, int(window_seconds - (now - window_started).total_seconds()))
    return count <= limit, retry_after
