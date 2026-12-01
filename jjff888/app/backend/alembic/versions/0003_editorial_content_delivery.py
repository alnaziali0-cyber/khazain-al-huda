"""Add immutable publication feed and backfill currently approved editorial items."""
from __future__ import annotations

import hashlib
import json
from datetime import datetime, timezone

from alembic import op
import sqlalchemy as sa

revision = "0003_editorial_content_delivery"
down_revision = "0002_account_admin_editorial"
branch_labels = None
depends_on = None


def _safe_payload(row: dict) -> dict:
    metadata = row.get("source_metadata") or {}
    source = metadata.get("source") if isinstance(metadata, dict) else None
    allowed_source = {
        "source_name", "author", "edition", "locator", "rights_status",
        "rights_reference", "source_url", "license_url",
    }
    public_source = {
        key: value.strip()[:2048 if key in {"source_url", "license_url"} else 500]
        for key, value in (source.items() if isinstance(source, dict) else [])
        if key in allowed_source and isinstance(value, str) and value.strip()
    }
    content_metadata = metadata.get("content_metadata", {}) if isinstance(metadata, dict) else {}
    if not isinstance(content_metadata, dict):
        content_metadata = {}
    allowed_by_type = {
        "quran": {"surahNumber", "ayahs", "revelationType", "hasBasmala"},
        "dua": {"categoryKey", "occasionKey", "occasionLabel", "sequenceNumber"},
        "ziyarat": {"categoryKey", "occasionKey", "occasionLabel", "weekdayIndex", "sequenceNumber"},
        "library": {"book"},
        "audio": {"track"},
        "tasbih": {"counter"},
        "article": {"categoryKey", "tags"},
    }
    allowed = allowed_by_type.get(row["content_type"], set())
    safe_content = {key: value for key, value in content_metadata.items() if key in allowed}
    published_at = row.get("published_at")
    return {
        "id": row["id"],
        "content_type": row["content_type"],
        "content_key": row["content_key"],
        "title": row["title"],
        "body": row["body"],
        "source_metadata": {"source": public_source},
        "content_metadata": safe_content,
        "version": row["version"],
        "published_at": published_at.isoformat() if published_at else None,
    }


def upgrade() -> None:
    op.create_table(
        "editorial_delivery_events",
        sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
        sa.Column("content_id", sa.String(length=36), nullable=False),
        sa.Column("content_type", sa.String(length=40), nullable=False),
        sa.Column("content_key", sa.String(length=180), nullable=False),
        sa.Column("action", sa.String(length=20), nullable=False),
        sa.Column("version", sa.Integer(), nullable=False),
        sa.Column("payload_json", sa.JSON(), nullable=True),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index("ix_editorial_delivery_created", "editorial_delivery_events", ["created_at"])
    op.create_index("ix_editorial_delivery_content", "editorial_delivery_events", ["content_id", "id"])

    bind = op.get_bind()
    editorial = sa.table(
        "editorial_content",
        sa.column("id", sa.String), sa.column("content_type", sa.String),
        sa.column("content_key", sa.String), sa.column("title", sa.String),
        sa.column("body", sa.Text), sa.column("source_metadata", sa.JSON),
        sa.column("version", sa.Integer), sa.column("status", sa.String),
        sa.column("published_at", sa.DateTime(timezone=True)),
    )
    events = sa.table(
        "editorial_delivery_events",
        sa.column("content_id", sa.String), sa.column("content_type", sa.String),
        sa.column("content_key", sa.String), sa.column("action", sa.String),
        sa.column("version", sa.Integer), sa.column("payload_json", sa.JSON),
        sa.column("created_at", sa.DateTime(timezone=True)),
    )
    rows = bind.execute(sa.select(
        editorial.c.id, editorial.c.content_type, editorial.c.content_key,
        editorial.c.title, editorial.c.body, editorial.c.source_metadata,
        editorial.c.version, editorial.c.published_at,
    ).where(editorial.c.status == "approved").order_by(editorial.c.published_at, editorial.c.id)).mappings().all()
    for row in rows:
        snapshot = _safe_payload(dict(row))
        bind.execute(events.insert().values(
            content_id=row["id"], content_type=row["content_type"], content_key=row["content_key"],
            action="publish", version=row["version"], payload_json=snapshot,
            created_at=row["published_at"] or datetime.now(timezone.utc),
        ))


def downgrade() -> None:
    op.drop_index("ix_editorial_delivery_content", table_name="editorial_delivery_events")
    op.drop_index("ix_editorial_delivery_created", table_name="editorial_delivery_events")
    op.drop_table("editorial_delivery_events")
