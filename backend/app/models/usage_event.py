from datetime import UTC, datetime
from typing import TYPE_CHECKING
import uuid

from sqlalchemy import CheckConstraint, DateTime, ForeignKey, Integer, String, Text, func
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.test_execution import TestExecution

USAGE_EVENT_STATUSES = ("pending", "reported", "failed")
BILLPILOT_METER_EVENT_NAME = "billingcrash_completed_test_suites"


class UsageEvent(Base):
    """Billable usage-based monetization record for a completed test execution."""

    __tablename__ = "usage_events"
    __table_args__ = (
        CheckConstraint(
            "status IN ('pending', 'reported', 'failed')",
            name="ck_usage_events_status",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    execution_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("test_executions.id", ondelete="CASCADE"),
        nullable=False,
        unique=True,
        index=True,
    )
    stripe_customer_id: Mapped[str] = mapped_column(String(255), nullable=False)
    stripe_event_identifier: Mapped[str] = mapped_column(
        String(255),
        nullable=False,
        unique=True,
    )
    meter_event_name: Mapped[str] = mapped_column(
        String(100),
        nullable=False,
        default=BILLPILOT_METER_EVENT_NAME,
        server_default=BILLPILOT_METER_EVENT_NAME,
    )
    quantity: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
        default=1,
        server_default="1",
    )
    unit_price_minor: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
        default=200,
        server_default="200",
    )
    currency: Mapped[str] = mapped_column(
        String(3),
        nullable=False,
        default="USD",
        server_default="USD",
    )
    status: Mapped[str] = mapped_column(
        String(32),
        nullable=False,
        default="pending",
        server_default="pending",
        index=True,
    )
    retry_count: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
        default=0,
        server_default="0",
    )
    last_error: Mapped[str | None] = mapped_column(Text, nullable=True)
    reported_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True),
        nullable=True,
    )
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

    execution: Mapped["TestExecution"] = relationship(back_populates="usage_event")
