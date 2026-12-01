"""Account lifecycle, RBAC, editorial workflow and rate limiting."""
from alembic import op
import sqlalchemy as sa

revision = "0002_account_admin_editorial"
down_revision = "0001_initial"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("users", sa.Column("role", sa.String(length=20), nullable=False, server_default="user"))
    op.add_column("users", sa.Column("email_verified_at", sa.DateTime(timezone=True), nullable=True))

    op.create_table(
        "account_action_tokens",
        sa.Column("id", sa.String(length=36), primary_key=True),
        sa.Column("user_id", sa.String(length=36), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column("purpose", sa.String(length=30), nullable=False),
        sa.Column("token_hash", sa.String(length=64), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("expires_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("consumed_at", sa.DateTime(timezone=True), nullable=True),
        sa.UniqueConstraint("token_hash", name="uq_account_action_token_hash"),
    )
    op.create_index("ix_account_action_tokens_user_purpose", "account_action_tokens", ["user_id", "purpose"])

    op.create_table(
        "editorial_content",
        sa.Column("id", sa.String(length=36), primary_key=True),
        sa.Column("content_type", sa.String(length=40), nullable=False),
        sa.Column("content_key", sa.String(length=180), nullable=False),
        sa.Column("title", sa.String(length=300), nullable=False),
        sa.Column("body", sa.Text(), nullable=False),
        sa.Column("source_metadata", sa.JSON(), nullable=False),
        sa.Column("status", sa.String(length=20), nullable=False, server_default="draft"),
        sa.Column("version", sa.Integer(), nullable=False, server_default="1"),
        sa.Column("created_by", sa.String(length=36)),
        sa.Column("updated_by", sa.String(length=36)),
        sa.Column("reviewed_by", sa.String(length=36)),
        sa.Column("rejection_reason", sa.String(length=1000)),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("published_at", sa.DateTime(timezone=True)),
        sa.UniqueConstraint("content_type", "content_key", name="uq_editorial_type_key"),
    )
    op.create_index("ix_editorial_status_updated", "editorial_content", ["status", "updated_at"])

    op.create_table(
        "editorial_audit_events",
        sa.Column("id", sa.String(length=36), primary_key=True),
        sa.Column("content_id", sa.String(length=36), sa.ForeignKey("editorial_content.id", ondelete="CASCADE"), nullable=False),
        sa.Column("actor_user_id", sa.String(length=36), nullable=False),
        sa.Column("action", sa.String(length=30), nullable=False),
        sa.Column("from_status", sa.String(length=20)),
        sa.Column("to_status", sa.String(length=20)),
        sa.Column("note", sa.String(length=1000)),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index("ix_editorial_audit_content_created", "editorial_audit_events", ["content_id", "created_at"])

    op.create_table(
        "admin_audit_events",
        sa.Column("id", sa.String(length=36), primary_key=True),
        sa.Column("actor_user_id", sa.String(length=36), nullable=False),
        sa.Column("target_user_id", sa.String(length=36), nullable=False),
        sa.Column("action", sa.String(length=40), nullable=False),
        sa.Column("details", sa.JSON(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
    )
    op.create_index("ix_admin_audit_created", "admin_audit_events", ["created_at"])

    op.create_table(
        "rate_limit_buckets",
        sa.Column("key", sa.String(length=64), primary_key=True),
        sa.Column("window_started_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("count", sa.Integer(), nullable=False, server_default="0"),
    )


def downgrade() -> None:
    op.drop_table("rate_limit_buckets")
    op.drop_index("ix_admin_audit_created", table_name="admin_audit_events")
    op.drop_table("admin_audit_events")
    op.drop_index("ix_editorial_audit_content_created", table_name="editorial_audit_events")
    op.drop_table("editorial_audit_events")
    op.drop_index("ix_editorial_status_updated", table_name="editorial_content")
    op.drop_table("editorial_content")
    op.drop_index("ix_account_action_tokens_user_purpose", table_name="account_action_tokens")
    op.drop_table("account_action_tokens")
    op.drop_column("users", "email_verified_at")
    op.drop_column("users", "role")
