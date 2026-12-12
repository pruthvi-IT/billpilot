from datetime import UTC, datetime
import threading
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.integrations.stripe_client import (
    StripeAuthError,
    StripeConfigError,
    StripeIntegrationError,
    StripeRequestError,
    StripeSandboxClient,
    StripeSimulationTimeoutError,
    StripeTransientError,
)
from app.models.test_execution import TestExecution
from app.schemas.billing_configuration import BillingConfiguration
from app.schemas.test_scenario import REQUIRED_SCENARIO_TYPES
from app.services import (
    financial_verification_service,
    scenario_service,
    stripe_simulation_service,
    usage_billing_service,
)
from app.services.test_suite_service import get_test_suite

_exec_locks_guard = threading.Lock()
_execution_locks: dict[UUID, threading.Lock] = {}


def _get_execution_lock(suite_id: UUID) -> threading.Lock:
    with _exec_locks_guard:
        if suite_id not in _execution_locks:
            _execution_locks[suite_id] = threading.Lock()
        return _execution_locks[suite_id]


def execute_test_suite(db: Session, suite_id: UUID) -> TestExecution:
    """Validate an approved suite, create an execution record, and run Stripe simulation."""
    lock = _get_execution_lock(suite_id)
    if not lock.acquire(blocking=False):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="A test execution is already in progress for this test suite.",
        )

    try:
        return _execute_test_suite_locked(db, suite_id)
    finally:
        lock.release()


def _execute_test_suite_locked(db: Session, suite_id: UUID) -> TestExecution:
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

    proposed_config = BillingConfiguration.model_validate(suite.proposed_configuration)
    input_snapshot = {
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

    execution = TestExecution(
        test_suite_id=suite.id,
        status="pending",
        input_snapshot=input_snapshot,
    )
    db.add(execution)
    try:
        db.commit()
        db.refresh(execution)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to create test execution.",
        ) from exc

    execution.status = "running"
    execution.started_at = datetime.now(UTC)
    try:
        db.commit()
        db.refresh(execution)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to start test execution.",
        ) from exc

    try:
        client = StripeSandboxClient()
        evidence = stripe_simulation_service.run_simulation(
            client,
            execution_id=execution.id,
            suite_name=suite.name,
            proposed_config=proposed_config,
        )
    except StripeIntegrationError as exc:
        execution.status = "failed"
        execution.error_message = str(exc)
        try:
            db.commit()
        except SQLAlchemyError:
            db.rollback()

        if isinstance(exc, (StripeConfigError, StripeAuthError, StripeTransientError, StripeSimulationTimeoutError)):
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=str(exc),
            ) from exc
        if isinstance(exc, StripeRequestError):
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=str(exc),
            ) from exc
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Stripe simulation failed.",
        ) from exc

    updated_snapshot = dict(execution.input_snapshot)
    updated_snapshot["simulation_evidence"] = evidence.model_dump(mode="json")

    execution.stripe_test_clock_id = evidence.test_clock_id
    execution.stripe_customer_id = evidence.customer_id
    execution.stripe_subscription_id = evidence.subscription_id
    execution.input_snapshot = updated_snapshot

    try:
        db.commit()
        db.refresh(execution)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to persist simulation evidence.",
        ) from exc

    financial_verification_service.verify_execution(db, execution.id)
    try:
        usage_billing_service.record_and_report_usage_for_execution(db, execution.id)
    except Exception:
        # Billing reporting errors must never invalidate a completed execution.
        pass
    db.refresh(execution)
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
