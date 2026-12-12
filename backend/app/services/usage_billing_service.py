from datetime import UTC, datetime
import threading
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.orm import Session

from app.core.config import settings
from app.integrations.stripe_client import StripeIntegrationError, StripeSandboxClient
from app.models.test_execution import TestExecution
from app.models.test_result import TestResult
from app.models.usage_event import UsageEvent
from app.schemas.billing import UsageEventResponse, UsageSummaryResponse

_billing_locks_guard = threading.Lock()
_billing_locks: dict[UUID, threading.Lock] = {}


def _get_billing_lock(execution_id: UUID) -> threading.Lock:
    with _billing_locks_guard:
        if execution_id not in _billing_locks:
            _billing_locks[execution_id] = threading.Lock()
        return _billing_locks[execution_id]


def is_execution_eligible_for_billing(
    execution: TestExecution,
    results: list[TestResult],
) -> tuple[bool, str | None]:
    """Evaluate strict billing eligibility rules for a test execution."""
    if execution.status != "completed":
        return False, "Only completed executions are eligible for billing."
    if not results:
        return False, "Execution has no deterministic verification results."
    if any(r.status not in {"pass", "fail"} for r in results):
        return False, "Executions with error or skipped assertions are not billable."
    snapshot = execution.input_snapshot or {}
    if not isinstance(snapshot.get("simulation_evidence"), dict):
        return False, "Execution is missing Stripe simulation evidence."
    return True, None


def record_and_report_usage_for_execution(
    db: Session,
    execution_id: UUID,
    *,
    raise_on_ineligible: bool = False,
) -> UsageEvent | None:
    """Create at most one UsageEvent for an eligible execution and optionally report it."""
    lock = _get_billing_lock(execution_id)
    if not lock.acquire(blocking=False):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Usage billing is already in progress for this execution.",
        )

    try:
        execution = db.get(TestExecution, execution_id)
        if execution is None:
            if raise_on_ineligible:
                raise HTTPException(
                    status_code=status.HTTP_404_NOT_FOUND,
                    detail="Test execution not found.",
                )
            return None

        results = list(
            db.scalars(
                select(TestResult).where(TestResult.execution_id == execution_id)
            ).all()
        )
        eligible, reason = is_execution_eligible_for_billing(execution, results)
        if not eligible:
            if raise_on_ineligible:
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail=reason or "Execution is not eligible for billing.",
                )
            return None

        existing = db.scalar(
            select(UsageEvent).where(UsageEvent.execution_id == execution_id)
        )
        if existing is not None:
            if existing.status == "reported":
                return existing
            usage_event = existing
        else:
            customer_id = (settings.stripe_billing_customer_id or "").strip()
            usage_event = UsageEvent(
                execution_id=execution.id,
                stripe_customer_id=customer_id or "unconfigured",
                stripe_event_identifier=f"billpilot_exec_{execution.id}",
                meter_event_name=settings.stripe_billing_meter_event_name,
                quantity=1,
                unit_price_minor=settings.billing_unit_price_minor,
                currency=settings.billing_currency,
                status="pending",
                retry_count=0,
            )
            db.add(usage_event)
            try:
                db.commit()
                db.refresh(usage_event)
            except IntegrityError as exc:
                db.rollback()
                raced_existing = db.scalar(
                    select(UsageEvent).where(UsageEvent.execution_id == execution_id)
                )
                if raced_existing is not None:
                    if raced_existing.status == "reported":
                        return raced_existing
                    usage_event = raced_existing
                else:
                    if raise_on_ineligible:
                        raise HTTPException(
                            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                            detail="Failed to persist usage event.",
                        ) from exc
                    return None
            except SQLAlchemyError as exc:
                db.rollback()
                if raise_on_ineligible:
                    raise HTTPException(
                        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                        detail="Failed to persist usage event.",
                    ) from exc
                return None

        if not settings.billing_usage_reporting_enabled:
            return usage_event

        customer_id = (settings.stripe_billing_customer_id or "").strip()
        if not customer_id:
            usage_event.status = "failed"
            usage_event.last_error = "STRIPE_BILLING_CUSTOMER_ID is not configured."
            usage_event.retry_count += 1
            try:
                db.commit()
                db.refresh(usage_event)
            except SQLAlchemyError:
                db.rollback()
            return usage_event

        usage_event.stripe_customer_id = customer_id

        try:
            client = StripeSandboxClient(max_retries=settings.billing_max_retries)
            client.create_meter_event(
                event_name=usage_event.meter_event_name,
                stripe_customer_id=customer_id,
                identifier=usage_event.stripe_event_identifier,
                value=usage_event.quantity,
            )
            usage_event.status = "reported"
            usage_event.reported_at = datetime.now(UTC)
            usage_event.last_error = None
        except StripeIntegrationError as exc:
            usage_event.status = "failed"
            usage_event.retry_count += 1
            usage_event.last_error = str(exc)

        try:
            db.commit()
            db.refresh(usage_event)
        except SQLAlchemyError:
            db.rollback()

        return usage_event
    finally:
        lock.release()


def get_usage_event_for_execution(db: Session, execution_id: UUID) -> UsageEvent:
    """Retrieve the usage event for a given execution or raise HTTP 404."""
    execution = db.get(TestExecution, execution_id)
    if execution is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Test execution not found.",
        )

    usage_event = db.scalar(
        select(UsageEvent).where(UsageEvent.execution_id == execution_id)
    )
    if usage_event is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No usage event recorded for this execution.",
        )
    return usage_event


def list_usage_events(
    db: Session,
    limit: int = 50,
    offset: int = 0,
) -> UsageSummaryResponse:
    """List usage events and aggregate billing totals."""
    all_events = list(
        db.scalars(select(UsageEvent).order_by(UsageEvent.created_at.desc())).all()
    )
    reported = [e for e in all_events if e.status == "reported"]
    pending = [e for e in all_events if e.status == "pending"]
    failed = [e for e in all_events if e.status == "failed"]

    total_reported_minor = sum(e.quantity * e.unit_price_minor for e in reported)
    page_items = all_events[offset : offset + limit]

    return UsageSummaryResponse(
        total_events=len(all_events),
        reported_count=len(reported),
        pending_count=len(pending),
        failed_count=len(failed),
        total_reported_amount_minor=total_reported_minor,
        currency=settings.billing_currency,
        items=[UsageEventResponse.model_validate(item) for item in page_items],
    )
