from datetime import UTC, datetime
from uuid import UUID, uuid4

from fastapi import HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.execution_job import ExecutionJob
from app.models.test_execution import TestExecution
from app.schemas.billing_configuration import BillingConfiguration
from app.schemas.test_scenario import REQUIRED_SCENARIO_TYPES
from app.services import scenario_service
from app.services.test_suite_service import get_test_suite

ACTIVE_EXECUTION_STATUSES = ("pending", "queued", "running")

ALLOWED_EXECUTION_TRANSITIONS: dict[str, frozenset[str]] = {
    "pending": frozenset({"queued", "running", "failed", "cancelled"}),
    "queued": frozenset({"running", "failed", "cancelled"}),
    "running": frozenset({"queued", "completed", "failed", "cancelled"}),
    "completed": frozenset(),
    "failed": frozenset(),
    "cancelled": frozenset(),
}


def validate_execution_transition(current_status: str, target_status: str) -> None:
    """Enforce valid execution lifecycle transitions."""
    if current_status == target_status:
        return
    allowed = ALLOWED_EXECUTION_TRANSITIONS.get(current_status, frozenset())
    if target_status not in allowed:
        raise ValueError(
            f"Invalid execution status transition: {current_status} -> {target_status}."
        )


def execute_test_suite(
    db: Session,
    suite_id: UUID,
    *,
    idempotency_key: str | None = None,
) -> TestExecution:
    """Validate an approved suite, persist a queued execution + durable job, and return immediately."""
    suite = get_test_suite(db, suite_id)

    if suite.status != "approved":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Only approved test suites can be executed.",
        )
    if not suite.extracted_rules or suite.clarification_questions:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Test suite must have complete extracted rules before execution.",
        )

    scenarios = scenario_service.list_scenarios_for_suite(db, suite_id)
    if not set(REQUIRED_SCENARIO_TYPES).issubset({s.scenario_type for s in scenarios}):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="All required lifecycle scenarios must exist before execution.",
        )

    clean_idem_key = (
        idempotency_key.strip()[:255]
        if idempotency_key and idempotency_key.strip()
        else None
    )

    if clean_idem_key is not None:
        existing_idem = db.scalar(
            select(TestExecution).where(
                TestExecution.test_suite_id == suite_id,
                TestExecution.idempotency_key == clean_idem_key,
            )
        )
        if existing_idem is not None:
            return existing_idem

    active_execution = db.scalar(
        select(TestExecution).where(
            TestExecution.test_suite_id == suite_id,
            TestExecution.status.in_(ACTIVE_EXECUTION_STATUSES),
        )
    )
    if active_execution is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="A test execution is already in progress for this test suite.",
        )

    proposed_config = BillingConfiguration.model_validate(suite.proposed_configuration)
    input_snapshot = {
        "project_id": str(suite.project_id),
        "test_suite_name": suite.name,
        "extracted_rules": suite.extracted_rules,
        "proposed_configuration": proposed_config.model_dump(),
        "scenarios": [
            {
                "id": str(s.id),
                "name": s.name,
                "scenario_type": s.scenario_type,
                "execution_order": s.execution_order,
                "parameters": s.parameters,
                "expected_assertions": s.expected_assertions,
            }
            for s in scenarios
        ],
    }

    execution_id = uuid4()
    now = datetime.now(UTC)
    execution = TestExecution(
        id=execution_id,
        test_suite_id=suite.id,
        status="queued",
        current_stage="queued",
        attempt_count=0,
        idempotency_key=clean_idem_key,
        input_snapshot=input_snapshot,
    )
    job = ExecutionJob(
        execution_id=execution_id,
        status="queued",
        attempt_count=0,
        max_attempts=settings.execution_job_max_attempts,
        available_at=now,
    )
    db.add(execution)
    db.add(job)

    try:
        db.commit()
        db.refresh(execution)
    except IntegrityError as exc:
        db.rollback()
        if clean_idem_key is not None:
            existing_after_race = db.scalar(
                select(TestExecution).where(
                    TestExecution.test_suite_id == suite_id,
                    TestExecution.idempotency_key == clean_idem_key,
                )
            )
            if existing_after_race is not None:
                return existing_after_race
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="A test execution is already in progress for this test suite.",
        ) from exc
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to create test execution.",
        ) from exc

    return execution


def get_execution(db: Session, execution_id: UUID) -> TestExecution:
    """Retrieve a test execution by ID or raise HTTP 404."""
    execution = db.get(TestExecution, execution_id)
    if execution is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Test execution not found.",
        )
    return execution


def list_executions_for_suite(
    db: Session,
    suite_id: UUID,
    limit: int,
    offset: int,
) -> tuple[list[TestExecution], int]:
    """Return a paginated list of executions for a test suite."""
    get_test_suite(db, suite_id)

    total = (
        db.scalar(
            select(func.count())
            .select_from(TestExecution)
            .where(TestExecution.test_suite_id == suite_id)
        )
        or 0
    )
    items = list(
        db.scalars(
            select(TestExecution)
            .where(TestExecution.test_suite_id == suite_id)
            .order_by(TestExecution.created_at.desc())
            .limit(limit)
            .offset(offset)
        ).all()
    )
    return items, total
