"""Browser identity and versioned introductory practice progress."""
from alembic import op
import sqlalchemy as sa

revision = "0001"
down_revision = None
branch_labels = None
depends_on = None


def upgrade():
    op.create_table("users",
        sa.Column("id", sa.String(36), primary_key=True),
        sa.Column("issuer", sa.String(512), nullable=False),
        sa.Column("subject", sa.String(255), nullable=False),
        sa.Column("display_name", sa.String(255), nullable=False),
        sa.Column("active", sa.Boolean, nullable=False),
        sa.UniqueConstraint("issuer", "subject"))
    op.create_table("browser_sessions",
        sa.Column("token_hash", sa.String(64), primary_key=True),
        sa.Column("user_id", sa.String(36), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column("csrf_token", sa.String(128), nullable=False),
        sa.Column("expires_at", sa.Integer, nullable=False))
    op.create_index("ix_browser_sessions_user_id", "browser_sessions", ["user_id"])
    op.create_index("ix_browser_sessions_expires_at", "browser_sessions", ["expires_at"])
    op.create_table("login_attempts",
        sa.Column("state_hash", sa.String(64), primary_key=True),
        sa.Column("browser_hash", sa.String(64), nullable=False),
        sa.Column("nonce", sa.String(128), nullable=False),
        sa.Column("verifier", sa.String(128), nullable=False),
        sa.Column("expires_at", sa.Integer, nullable=False))
    op.create_index("ix_login_attempts_expires_at", "login_attempts", ["expires_at"])
    op.create_table("enrollments",
        sa.Column("id", sa.String(36), primary_key=True),
        sa.Column("user_id", sa.String(36), sa.ForeignKey("users.id", ondelete="CASCADE"), nullable=False),
        sa.Column("course_version_id", sa.String(100), nullable=False),
        sa.UniqueConstraint("user_id", "course_version_id"))
    op.create_index("ix_enrollments_user_id", "enrollments", ["user_id"])
    op.create_table("lesson_progress",
        sa.Column("enrollment_id", sa.String(36), sa.ForeignKey("enrollments.id", ondelete="CASCADE"), primary_key=True),
        sa.Column("lesson_version_id", sa.String(100), primary_key=True),
        sa.Column("completed_at", sa.Integer, nullable=False))


def downgrade():
    for table in ["lesson_progress", "enrollments", "login_attempts", "browser_sessions", "users"]:
        op.drop_table(table)
