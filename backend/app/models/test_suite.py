from datetime import UTC, datetime
from typing import TYPE_CHECKING, Any
import uuid

from sqlalchemy import CheckConstraint, DateTime, ForeignKey, String, Text, func
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.models.project import Project
    from app.models.test_execution import TestExecution
    from app.models.test_scenario import TestScenario

TEST_SUITE_STATUSES = (
    "draft",
    "analyzing",
    "needs_clarification",
    "ready_for_review",
    "approved",
    "failed",
)


class TestSuite(Base):
    """Billing policy, proposed Stripe configuration, and generated scenarios."""

    __tablename__ = "test_suites"
    __table_args__ = (
        CheckConstraint(
            "status IN ('draft', 'analyzing', 'needs_clarification', "
            "'ready_for_review', 'approved', 'failed')",
            name="ck_test_suites_status",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    project_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("projects.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    name: Mapped[str] = mapped_column(String(150), nullable=False)
    billing_policy: Mapped[str] = mapped_column(Text, nullable=False)
    proposed_configuration: Mapped[dict[str, Any]] = mapped_column(
        JSONB,
        nullable=False,
    )
    extracted_rules: Mapped[dict[str, Any] | list[Any] | None] = mapped_column(
        JSONB,
        nullable=True,
    )
    clarification_questions: Mapped[list[Any] | dict[str, Any] | None] = mapped_column(
        JSONB,
        nullable=True,
    )
    status: Mapped[str] = mapped_column(
        String(32),
        nullable=False,
        default="draft",
        server_default="draft",
        index=True,
    )
    approved_at: Mapped[datetime | None] = mapped_column(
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

    project: Mapped["Project"] = relationship(back_populates="test_suites")
    scenarios: Mapped[list["TestScenario"]] = relationship(
        back_populates="test_suite",
        cascade="all, delete-orphan",
    )
    executions: Mapped[list["TestExecution"]] = relationship(
        back_populates="test_suite",
        cascade="all, delete-orphan",
    )
