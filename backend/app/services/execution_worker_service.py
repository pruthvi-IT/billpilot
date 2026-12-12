import asyncio
from datetime import UTC, datetime, timedelta
import logging
import time
from typing import Any
from uuid import UUID, uuid4

from sqlalchemy import and_, or_, select
from sqlalchemy.exc import OperationalError, SQLAlchemyError
from sqlalchemy.orm import Session, sessionmaker

from app.core.config import settings
from app.integrations.stripe_client import (
    StripeAuthError,
    StripeConfigError,
    StripeRequestError,
    StripeSandboxClient,
    StripeSimulationTimeoutError,
    StripeTransientError,
)
from app.models.execution_job import ExecutionJob
from app.models.test_execution import TestExecution
from app.models.test_suite import TestSuite
from app.schemas.billing_configuration import BillingConfiguration
from app.services import (
    financial_verification_service,
    stripe_simulation_service,
    usage_billing_service,
)

logger = logging.getLogger(__name__)


def _sanitize_error(exc: Exception) -> str:
    msg = str(exc).strip() or exc.__class__.__name__
    if "postgresql://" in msg or "postgres://" in msg:
        return "Database error occurred during execution."
    return msg[:1000]


def _is_retryable_error(exc: Exception) -> bool:
    return isinstance(
        exc,
        (StripeTransientError, StripeSimulationTimeoutError, OperationalError),
    )


def _is_permanent_stripe_error(exc: Exception) -> bool:
    return isinstance(exc, (StripeConfigError, StripeAuthError, StripeRequestError))


def claim_next_job(db: Session, *, worker_id: str) -> ExecutionJob | None:
    """Atomically claim the next available or lease-expired execution job."""
    now = datetime.now(UTC)
    stmt = (
        select(ExecutionJob)
        .where(
            or_(
                and_(
                    ExecutionJob.status == "queued",
                    ExecutionJob.available_at <= now,
                ),
                and_(
                    ExecutionJob.status == "running",
                    ExecutionJob.lease_expires_at.is_not(None),
                    ExecutionJob.lease_expires_at < now,
                ),
            )
        )
        .order_by(ExecutionJob.available_at.asc())
        .limit(1)
        .with_for_update(skip_locked=True)
    )
    job = db.scalar(stmt)
    if job is None:
        return None

    execution = db.get(TestExecution, job.execution_id)
    if execution is None or execution.status in ("completed", "failed", "cancelled"):
        job.status = "cancelled"
        job.lease_expires_at = None
        db.commit()
        return None

    job.status = "running"
    job.attempt_count += 1
    job.worker_id = worker_id
    job.heartbeat_at = now
    job.lease_expires_at = now + timedelta(
        seconds=settings.execution_job_lease_seconds
    )

    execution.status = "running"
    execution.attempt_count = job.attempt_count
    if execution.started_at is None:
        execution.started_at = now
    if not execution.current_stage or execution.current_stage in ("queued", "retrying"):
        execution.current_stage = "running"
    execution.error_message = None

    try:
        db.commit()
        db.refresh(job)
    except SQLAlchemyError:
        db.rollback()
        return None

    return job


def _update_checkpoint_and_heartbeat(
    db: Session,
    *,
    execution_id: UUID,
    job_id: UUID,
    worker_id: str,
    checkpoint: dict[str, Any] | None = None,
    stage: str | None = None,
) -> None:
    now = datetime.now(UTC)
    execution = db.get(TestExecution, execution_id)
    job = db.get(ExecutionJob, job_id)
    if execution is not None:
        if checkpoint is not None:
            snapshot = dict(execution.input_snapshot or {})
            snapshot["simulation_checkpoint"] = checkpoint
            execution.input_snapshot = snapshot
            if checkpoint.get("test_clock_id"):
                execution.stripe_test_clock_id = str(checkpoint["test_clock_id"])
            if checkpoint.get("customer_id"):
                execution.stripe_customer_id = str(checkpoint["customer_id"])
            if checkpoint.get("subscription_id"):
                execution.stripe_subscription_id = str(checkpoint["subscription_id"])
        if stage is not None:
            execution.current_stage = stage
    if job is not None and job.status == "running" and job.worker_id == worker_id:
        job.heartbeat_at = now
        job.lease_expires_at = now + timedelta(
            seconds=settings.execution_job_lease_seconds
        )
    db.commit()


def _record_job_failure(
    db: Session,
    *,
    job_id: UUID,
    execution_id: UUID,
    error_message: str,
    retryable: bool,
) -> None:
    now = datetime.now(UTC)
    db.rollback()
    job = db.get(ExecutionJob, job_id)
    execution = db.get(TestExecution, execution_id)
    if job is None or execution is None:
        return

    if retryable and job.attempt_count < job.max_attempts:
        backoff_seconds = settings.execution_job_retry_base_seconds * (
            2 ** max(0, job.attempt_count - 1)
        )
        job.status = "queued"
        job.available_at = now + timedelta(seconds=backoff_seconds)
        job.lease_expires_at = None
        job.last_error = error_message

        execution.status = "queued"
        execution.current_stage = "retrying"
        execution.error_message = error_message
    else:
        job.status = "failed"
        job.lease_expires_at = None
        job.last_error = error_message

        execution.status = "failed"
        execution.current_stage = "failed"
        execution.completed_at = execution.completed_at or now
        execution.error_message = error_message

    db.commit()


def process_execution_job(
    db: Session,
    job_id: UUID,
    *,
    worker_id: str = "inline-worker",
    session_factory: sessionmaker[Session] | None = None,
) -> TestExecution:
    """Execute a claimed ExecutionJob with checkpoints, heartbeats, and safe recovery."""
    job = db.get(ExecutionJob, job_id)
    if job is None:
        raise ValueError(f"ExecutionJob {job_id} not found.")

    execution = db.get(TestExecution, job.execution_id)
    if execution is None:
        raise ValueError(f"TestExecution {job.execution_id} not found.")

    suite = db.get(TestSuite, execution.test_suite_id)
    suite_name = (
        suite.name
        if suite is not None
        else str(execution.input_snapshot.get("test_suite_name") or "BillPilot Suite")
    )

    last_heartbeat_monotonic = 0.0

    def _run_short_db_update(
        *, checkpoint: dict[str, Any] | None = None, stage: str | None = None
    ) -> None:
        if session_factory is not None:
            with session_factory() as short_db:
                _update_checkpoint_and_heartbeat(
                    short_db,
                    execution_id=execution.id,
                    job_id=job.id,
                    worker_id=worker_id,
                    checkpoint=checkpoint,
                    stage=stage,
                )
        else:
            _update_checkpoint_and_heartbeat(
                db,
                execution_id=execution.id,
                job_id=job.id,
                worker_id=worker_id,
                checkpoint=checkpoint,
                stage=stage,
            )

    def _on_checkpoint(cp_data: dict[str, Any], stage: str) -> None:
        nonlocal last_heartbeat_monotonic
        last_heartbeat_monotonic = time.monotonic()
        _run_short_db_update(checkpoint=cp_data, stage=stage)

    def _heartbeat() -> None:
        nonlocal last_heartbeat_monotonic
        now_mono = time.monotonic()
        if now_mono - last_heartbeat_monotonic < settings.execution_job_heartbeat_seconds:
            return
        last_heartbeat_monotonic = now_mono
        _run_short_db_update()

    try:
        proposed_config = BillingConfiguration.model_validate(
            execution.input_snapshot["proposed_configuration"]
        )
        existing_checkpoint = execution.input_snapshot.get("simulation_checkpoint")

        client = StripeSandboxClient()
        evidence = stripe_simulation_service.run_simulation(
            client,
            execution_id=execution.id,
            suite_name=suite_name,
            proposed_config=proposed_config,
            checkpoint=existing_checkpoint,
            on_checkpoint=_on_checkpoint,
            heartbeat=_heartbeat,
        )

        # Refresh execution to ensure latest snapshot before final merge.
        db.refresh(execution)
        updated_snapshot = dict(execution.input_snapshot)
        updated_snapshot["simulation_evidence"] = evidence.model_dump(mode="json")

        execution.stripe_test_clock_id = evidence.test_clock_id
        execution.stripe_customer_id = evidence.customer_id
        execution.stripe_subscription_id = evidence.subscription_id
        execution.current_stage = "verifying_assertions"
        execution.input_snapshot = updated_snapshot
        db.commit()
        db.refresh(execution)

        financial_verification_service.verify_execution(db, execution.id)

        db.refresh(execution)
        db.refresh(job)
        execution.current_stage = "completed"
        job.status = "completed"
        job.lease_expires_at = None
        job.last_error = None
        db.commit()
        db.refresh(execution)

        try:
            usage_billing_service.record_and_report_usage_for_execution(
                db, execution.id
            )
        except Exception:
            # Billing reporting errors must never invalidate a completed execution.
            logger.warning(
                "Usage billing failed for completed execution_id=%s; remains recoverable.",
                execution.id,
            )

        return execution
    except Exception as exc:
        safe_msg = _sanitize_error(exc)
        retryable = _is_retryable_error(exc) and not _is_permanent_stripe_error(exc)
        logger.warning(
            "Execution job failed: execution_id=%s job_id=%s attempt=%s retryable=%s error=%s",
            execution.id,
            job.id,
            job.attempt_count,
            retryable,
            safe_msg,
        )
        if session_factory is not None:
            with session_factory() as err_db:
                _record_job_failure(
                    err_db,
                    job_id=job.id,
                    execution_id=execution.id,
                    error_message=safe_msg,
                    retryable=retryable,
                )
        else:
            _record_job_failure(
                db,
                job_id=job.id,
                execution_id=execution.id,
                error_message=safe_msg,
                retryable=retryable,
            )
        return db.get(TestExecution, execution.id) or execution


def process_next_job(
    db: Session,
    *,
    worker_id: str = "inline-worker",
    session_factory: sessionmaker[Session] | None = None,
) -> TestExecution | None:
    """Claim and process the next available execution job, if any."""
    job = claim_next_job(db, worker_id=worker_id)
    if job is None:
        return None
    return process_execution_job(
        db,
        job.id,
        worker_id=worker_id,
        session_factory=session_factory,
    )


def process_execution_by_id(
    db: Session,
    execution_id: UUID,
    *,
    worker_id: str = "test-worker",
) -> TestExecution:
    """Helper for deterministic worker execution of a specific queued execution."""
    job = db.scalar(
        select(ExecutionJob).where(ExecutionJob.execution_id == execution_id)
    )
    if job is None:
        raise ValueError(f"No ExecutionJob found for execution {execution_id}.")
    claimed = claim_next_job(db, worker_id=worker_id)
    if claimed is None or claimed.id != job.id:
        # Force claim for specific job if needed in unit test.
        now = datetime.now(UTC)
        job.status = "running"
        job.attempt_count += 1
        job.worker_id = worker_id
        job.heartbeat_at = now
        job.lease_expires_at = now + timedelta(
            seconds=settings.execution_job_lease_seconds
        )
        execution = db.get(TestExecution, execution_id)
        if execution is not None:
            execution.status = "running"
            execution.attempt_count = job.attempt_count
            execution.started_at = execution.started_at or now
        db.commit()
    return process_execution_job(db, job.id, worker_id=worker_id)


class ExecutionWorker:
    """Lightweight asyncio-managed background worker using PostgreSQL job polling."""

    def __init__(self, session_factory: sessionmaker[Session]) -> None:
        self._session_factory = session_factory
        self._worker_id = f"render-worker-{uuid4().hex[:8]}"
        self._stop_event = asyncio.Event()
        self._task: asyncio.Task[None] | None = None

    @property
    def worker_id(self) -> str:
        return self._worker_id

    @property
    def is_running(self) -> bool:
        return self._task is not None and not self._task.done()

    def start(self) -> None:
        if self._task is not None and not self._task.done():
            return
        self._stop_event.clear()
        self._task = asyncio.create_task(self._run_loop(), name="billpilot-exec-worker")
        logger.info("Started execution worker: worker_id=%s", self._worker_id)

    async def stop(self, timeout_seconds: float = 10.0) -> None:
        self._stop_event.set()
        if self._task is None:
            return
        try:
            await asyncio.wait_for(self._task, timeout=timeout_seconds)
        except TimeoutError:
            self._task.cancel()
            try:
                await self._task
            except asyncio.CancelledError:
                pass
        logger.info("Stopped execution worker: worker_id=%s", self._worker_id)

    def _poll_once_sync(self) -> bool:
        with self._session_factory() as db:
            processed = process_next_job(
                db,
                worker_id=self._worker_id,
                session_factory=self._session_factory,
            )
            return processed is not None

    async def _run_loop(self) -> None:
        while not self._stop_event.is_set():
            did_work = False
            try:
                did_work = await asyncio.to_thread(self._poll_once_sync)
            except Exception:
                logger.exception("Unhandled error in execution worker poll loop.")

            if did_work:
                continue

            try:
                await asyncio.wait_for(
                    self._stop_event.wait(),
                    timeout=settings.execution_worker_poll_interval_seconds,
                )
            except TimeoutError:
                continue
