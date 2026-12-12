"""add execution_jobs table and durable execution metadata

Revision ID: 5d8e2f1a9b3c
Revises: 4c9d1e2f3a4b
Create Date: 2026-12-12 21:45:00.000000

"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = "5d8e2f1a9b3c"
down_revision: Union[str, Sequence[str], None] = "4c9d1e2f3a4b"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Add durable execution metadata, partial unique indexes, and execution_jobs table."""
    op.add_column(
        "test_executions",
        sa.Column("current_stage", sa.String(length=64), nullable=True),
    )
    op.add_column(
        "test_executions",
        sa.Column(
            "attempt_count",
            sa.Integer(),
            nullable=False,
            server_default="0",
        ),
    )
    op.add_column(
        "test_executions",
        sa.Column("idempotency_key", sa.String(length=255), nullable=True),
    )

    op.drop_constraint(
        "ck_test_executions_status",
        "test_executions",
        type_="check",
    )
    op.create_check_constraint(
        "ck_test_executions_status",
        "test_executions",
        "status IN ('pending', 'queued', 'running', 'completed', 'failed', 'cancelled')",
    )

    op.create_index(
        "uq_test_executions_active_suite",
        "test_executions",
        ["test_suite_id"],
        unique=True,
        postgresql_where=sa.text("status IN ('pending', 'queued', 'running')"),
    )
    op.create_index(
        "uq_test_executions_suite_idempotency",
        "test_executions",
        ["test_suite_id", "idempotency_key"],
        unique=True,
        postgresql_where=sa.text("idempotency_key IS NOT NULL"),
    )

    op.create_table(
        "execution_jobs",
        sa.Column("id", sa.UUID(), nullable=False),
        sa.Column("execution_id", sa.UUID(), nullable=False),
        sa.Column(
            "status",
            sa.String(length=32),
            nullable=False,
            server_default="queued",
        ),
        sa.Column(
            "attempt_count",
            sa.Integer(),
            nullable=False,
            server_default="0",
        ),
        sa.Column(
            "max_attempts",
            sa.Integer(),
            nullable=False,
            server_default="3",
        ),
        sa.Column(
            "available_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.text("now()"),
        ),
        sa.Column("worker_id", sa.String(length=128), nullable=True),
        sa.Column("lease_expires_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("heartbeat_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("last_error", sa.Text(), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.text("now()"),
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.text("now()"),
        ),
        sa.CheckConstraint(
            "status IN ('queued', 'running', 'completed', 'failed', 'cancelled')",
            name="ck_execution_jobs_status",
        ),
        sa.CheckConstraint(
            "attempt_count >= 0 AND max_attempts >= 1",
            name="ck_execution_jobs_attempts",
        ),
        sa.ForeignKeyConstraint(
            ["execution_id"],
            ["test_executions.id"],
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        op.f("ix_execution_jobs_available_at"),
        "execution_jobs",
        ["available_at"],
        unique=False,
    )
    op.create_index(
        "ix_execution_jobs_claimable",
        "execution_jobs",
        ["status", "available_at"],
        unique=False,
    )
    op.create_index(
        op.f("ix_execution_jobs_execution_id"),
        "execution_jobs",
        ["execution_id"],
        unique=True,
    )
    op.create_index(
        op.f("ix_execution_jobs_lease_expires_at"),
        "execution_jobs",
        ["lease_expires_at"],
        unique=False,
    )
    op.create_index(
        op.f("ix_execution_jobs_status"),
        "execution_jobs",
        ["status"],
        unique=False,
    )


def downgrade() -> None:
    """Remove execution_jobs table and durable execution metadata."""
    op.drop_index(op.f("ix_execution_jobs_status"), table_name="execution_jobs")
    op.drop_index(op.f("ix_execution_jobs_lease_expires_at"), table_name="execution_jobs")
    op.drop_index(op.f("ix_execution_jobs_execution_id"), table_name="execution_jobs")
    op.drop_index("ix_execution_jobs_claimable", table_name="execution_jobs")
    op.drop_index(op.f("ix_execution_jobs_available_at"), table_name="execution_jobs")
    op.drop_table("execution_jobs")

    op.drop_index("uq_test_executions_suite_idempotency", table_name="test_executions")
    op.drop_index("uq_test_executions_active_suite", table_name="test_executions")

    op.drop_constraint(
        "ck_test_executions_status",
        "test_executions",
        type_="check",
    )
    op.create_check_constraint(
        "ck_test_executions_status",
        "test_executions",
        "status IN ('pending', 'running', 'completed', 'failed', 'cancelled')",
    )

    op.drop_column("test_executions", "idempotency_key")
    op.drop_column("test_executions", "attempt_count")
    op.drop_column("test_executions", "current_stage")
