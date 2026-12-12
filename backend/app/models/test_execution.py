from datetime import UTC, datetime
from typing import TYPE_CHECKING, Any
import uuid

from sqlalchemy import (
    CheckConstraint,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    String,
    Text,
    func,
    text,
)
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.execution_job import ExecutionJob
    from app.models.test_result import TestResult
    from app.models.test_suite import TestSuite
    from app.models.usage_event import UsageEvent

TEST_EXECUTION_STATUSES = (
    "pending",
    "queued",
    "running",
    "completed",
    "failed",
    "cancelled",
)


class TestExecution(Base):
    """Individual execution of an approved test suite."""

    __tablename__ = "test_executions"
    __table_args__ = (
        CheckConstraint(
            "status IN ('pending', 'queued', 'running', 'completed', 'failed', 'cancelled')",
            name="ck_test_executions_status",
        ),
        Index(
            "uq_test_executions_active_suite",
            "test_suite_id",
            unique=True,
            postgresql_where=text("status IN ('pending', 'queued', 'running')"),
        ),
        Index(
            "uq_test_executions_suite_idempotency",
            "test_suite_id",
            "idempotency_key",
            unique=True,
            postgresql_where=text("idempotency_key IS NOT NULL"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    test_suite_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("test_suites.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    status: Mapped[str] = mapped_column(
        String(32),
        nullable=False,
        default="queued",
        server_default="queued",
        index=True,
    )
    current_stage: Mapped[str | None] = mapped_column(
        String(64),
        nullable=True,
    )
    attempt_count: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
        default=0,
        server_default="0",
    )
    idempotency_key: Mapped[str | None] = mapped_column(
        String(255),
        nullable=True,
    )
    input_snapshot: Mapped[dict[str, Any]] = mapped_column(
        JSONB,
        nullable=False,
    )
    stripe_test_clock_id: Mapped[str | None] = mapped_column(String(255), nullable=True)
    stripe_customer_id: Mapped[str | None] = mapped_column(String(255), nullable=True)
    stripe_subscription_id: Mapped[str | None] = mapped_column(String(255), nullable=True)
    started_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True),
        nullable=True,
    )
    completed_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True),
        nullable=True,
    )
    error_message: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(UTC),
        server_default=func.now(),
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(UTC),
        server_default=func.now(),
        onupdate=lambda: datetime.now(UTC),
    )

    test_suite: Mapped["TestSuite"] = relationship(back_populates="executions")
    job: Mapped["ExecutionJob | None"] = relationship(
        back_populates="execution",
        uselist=False,
        cascade="all, delete-orphan",
    )
    results: Mapped[list["TestResult"]] = relationship(
        back_populates="execution",
        cascade="all, delete-orphan",
    )
    usage_event: Mapped["UsageEvent | None"] = relationship(
        back_populates="execution",
        uselist=False,
        cascade="all, delete-orphan",
    )
