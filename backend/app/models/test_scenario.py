from datetime import UTC, datetime
from typing import TYPE_CHECKING, Any
import uuid

from sqlalchemy import CheckConstraint, DateTime, ForeignKey, Integer, String, Text, func
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.test_result import TestResult
    from app.models.test_suite import TestSuite

SCENARIO_TYPES = (
    "free_trial",
    "first_paid_invoice",
    "subscription_renewal",
)


class TestScenario(Base):
    """Individual billing test scenario belonging to a test suite."""

    __tablename__ = "test_scenarios"
    __table_args__ = (
        CheckConstraint(
            "scenario_type IN ('free_trial', 'first_paid_invoice', 'subscription_renewal')",
            name="ck_test_scenarios_scenario_type",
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
    name: Mapped[str] = mapped_column(String(200), nullable=False)
    description: Mapped[str | None] = mapped_column(Text, nullable=True)
    scenario_type: Mapped[str] = mapped_column(
        String(50),
        nullable=False,
        index=True,
    )
    execution_order: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
        default=1,
    )
    parameters: Mapped[dict[str, Any]] = mapped_column(
        JSONB,
        nullable=False,
        default=dict,
    )
    expected_assertions: Mapped[dict[str, Any] | list[Any]] = mapped_column(
        JSONB,
        nullable=False,
        default=dict,
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=lambda: datetime.now(UTC),
        server_default=func.now(),
    )

    test_suite: Mapped["TestSuite"] = relationship(back_populates="scenarios")
    results: Mapped[list["TestResult"]] = relationship(
        back_populates="scenario",
        cascade="all, delete-orphan",
    )
