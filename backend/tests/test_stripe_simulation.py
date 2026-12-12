from collections.abc import Generator
from datetime import UTC, datetime
from types import SimpleNamespace
from unittest.mock import MagicMock, patch
from uuid import UUID, uuid4

from fastapi.testclient import TestClient
import pytest
import stripe

from app.api.dependencies import get_current_user
from app.db.session import get_db
from app.integrations.stripe_client import (
    StripeAuthError,
    StripeConfigError,
    StripeSandboxClient,
    StripeTransientError,
    validate_stripe_test_key,
)
from app.main import app
from app.schemas.auth import UserProfileResponse
from app.schemas.billing_configuration import BillingConfiguration
from app.schemas.stripe_evidence import InvoiceEvidence, SimulationEvidence
from app.services.stripe_simulation_service import run_simulation
from tests.test_projects_and_suites import FakeSession
from tests.test_scenarios_and_approval import (
    _create_ready_suite,
    _mock_gemini_scenarios,
)


@pytest.fixture
def fake_db() -> Generator[FakeSession, None, None]:
    session = FakeSession()

    def override_get_db() -> Generator[FakeSession, None, None]:
        yield session

    app.dependency_overrides[get_db] = override_get_db
    app.dependency_overrides[get_current_user] = lambda: UserProfileResponse(
        email="engineering@example.com",
        name="CloudDesk Engineering",
        workspace="CloudDesk",
        account_type="demo",
    )
    try:
        yield session
    finally:
        app.dependency_overrides.clear()


client = TestClient(app)


def _create_approved_suite(fake_db: FakeSession) -> str:
    suite_id = _create_ready_suite(fake_db)
    with patch(
        "app.integrations.gemini_client.generate_test_scenarios",
        return_value=_mock_gemini_scenarios(),
    ):
        assert (
            client.post(f"/api/v1/test-suites/{suite_id}/generate-scenarios").status_code
            == 200
        )
    assert client.post(f"/api/v1/test-suites/{suite_id}/approve").status_code == 200
    return suite_id


def test_validate_stripe_test_key() -> None:
    """Verify only Stripe test-mode secret keys are accepted."""
    assert validate_stripe_test_key("sk_test_123") == "sk_test_123"
    assert validate_stripe_test_key("rk_test_456") == "rk_test_456"

    for bad_key in ("", "   ", None, "sk_live_123", "rk_live_456", "pk_test_123"):
        with pytest.raises(StripeConfigError):
            validate_stripe_test_key(bad_key)


def test_stripe_client_retry_and_livemode_guard() -> None:
    """Verify retries on transient errors, no retry on auth errors, and livemode guard."""
    mock_sdk = MagicMock()
    mock_sdk.v1.products.create.side_effect = stripe.AuthenticationError("bad key")
    with patch("app.integrations.stripe_client.StripeClient", return_value=mock_sdk):
        sb_client = StripeSandboxClient("sk_test_123", max_retries=2)
        with pytest.raises(StripeAuthError):
            sb_client.create_product(name="Test", execution_id=uuid4())
    assert mock_sdk.v1.products.create.call_count == 1

    mock_sdk.reset_mock()
    mock_sdk.v1.products.create.side_effect = stripe.APIConnectionError("network")
    with (
        patch("app.integrations.stripe_client.StripeClient", return_value=mock_sdk),
        patch("app.integrations.stripe_client.time.sleep"),
    ):
        sb_client = StripeSandboxClient("sk_test_123", max_retries=2)
        with pytest.raises(StripeTransientError):
            sb_client.create_product(name="Test", execution_id=uuid4())
    assert mock_sdk.v1.products.create.call_count == 3

    mock_sdk.reset_mock()
    mock_sdk.v1.products.create.side_effect = None
    mock_sdk.v1.products.create.return_value = SimpleNamespace(
        id="prod_live", livemode=True
    )
    with patch("app.integrations.stripe_client.StripeClient", return_value=mock_sdk):
        sb_client = StripeSandboxClient("sk_test_123")
        with pytest.raises(StripeConfigError):
            sb_client.create_product(name="Test", execution_id=uuid4())


def test_run_simulation_uses_proposed_config_only() -> None:
    """Verify CloudDesk simulation creates resources from proposed_configuration only."""
    mock_client = MagicMock(spec=StripeSandboxClient)
    mock_client.create_test_clock.return_value = SimpleNamespace(id="clock_1", livemode=False)
    mock_client.create_customer.return_value = SimpleNamespace(id="cus_1", livemode=False)
    mock_client.create_product.return_value = SimpleNamespace(id="prod_1", livemode=False)
    mock_client.create_recurring_price.return_value = SimpleNamespace(id="price_1", livemode=False)
    mock_client.create_subscription.return_value = SimpleNamespace(id="sub_1", livemode=False)
    mock_client.retrieve_test_clock.return_value = SimpleNamespace(id="clock_1", status="ready")

    inv_trial = SimpleNamespace(
        id="in_trial",
        status="paid",
        amount_due=0,
        amount_paid=0,
        subtotal=0,
        total=0,
        currency="usd",
        billing_reason="subscription_create",
        created=1000,
        livemode=False,
        lines=SimpleNamespace(data=[]),
    )
    inv_paid = SimpleNamespace(
        id="in_paid",
        status="paid",
        amount_due=2900,
        amount_paid=2900,
        subtotal=2900,
        total=2900,
        currency="usd",
        billing_reason="subscription_cycle",
        created=2000,
        livemode=False,
        lines=SimpleNamespace(data=[]),
    )
    inv_renewal = SimpleNamespace(
        id="in_renewal",
        status="paid",
        amount_due=2900,
        amount_paid=2900,
        subtotal=2900,
        total=2900,
        currency="usd",
        billing_reason="subscription_cycle",
        created=3000,
        livemode=False,
        lines=SimpleNamespace(data=[]),
    )
    mock_client.list_subscription_invoices.side_effect = [
        [inv_trial],
        [inv_trial, inv_paid],
        [inv_trial, inv_paid, inv_renewal],
    ]
    mock_client.retrieve_invoice.side_effect = [inv_trial, inv_paid, inv_renewal]

    proposed = BillingConfiguration(
        currency="USD",
        recurring_price_minor=2900,
        billing_interval="month",
        trial_days=14,
        discount_enabled=False,
        discount_percent=0,
        discount_duration_months=0,
        tax_enabled=False,
        quantity=1,
    )

    evidence = run_simulation(
        mock_client,
        execution_id=uuid4(),
        suite_name="CloudDesk",
        proposed_config=proposed,
    )

    mock_client.create_coupon.assert_not_called()
    assert evidence.initial_invoices[0].amount_paid_minor == 0
    assert evidence.first_paid_invoices[0].amount_paid_minor == 2900
    assert evidence.renewal_invoices[0].amount_paid_minor == 2900


def test_execute_test_suite_api_and_worker_persistence(fake_db: FakeSession) -> None:
    """Verify HTTP 202 enqueue, durable job persistence, and worker completion."""
    from app.services import execution_worker_service

    ready_suite_id = _create_ready_suite(fake_db)
    unapproved = client.post(f"/api/v1/test-suites/{ready_suite_id}/executions")
    assert unapproved.status_code == 409

    approved_suite_id = _create_approved_suite(fake_db)
    resp = client.post(
        f"/api/v1/test-suites/{approved_suite_id}/executions",
        headers={"Idempotency-Key": "idem-key-1"},
    )
    assert resp.status_code == 202
    body = resp.json()
    assert body["status"] == "queued"
    assert body["current_stage"] == "queued"
    assert len(fake_db.execution_jobs) == 1

    # Retrying same Idempotency-Key returns existing execution.
    retry_resp = client.post(
        f"/api/v1/test-suites/{approved_suite_id}/executions",
        headers={"Idempotency-Key": "idem-key-1"},
    )
    assert retry_resp.status_code == 202
    assert retry_resp.json()["id"] == body["id"]
    assert len(fake_db.test_executions) == 1

    # Different request while active returns 409.
    dup_resp = client.post(f"/api/v1/test-suites/{approved_suite_id}/executions")
    assert dup_resp.status_code == 409

    mocked_evidence = SimulationEvidence(
        livemode=False,
        test_clock_id="clock_test_1",
        customer_id="cus_test_1",
        product_id="prod_test_1",
        price_id="price_test_1",
        coupon_id=None,
        subscription_id="sub_test_1",
        initial_invoices=[
            InvoiceEvidence(
                invoice_id="in_1",
                status="paid",
                amount_due_minor=0,
                amount_paid_minor=0,
                subtotal_minor=0,
                total_minor=0,
                currency="USD",
            )
        ],
        first_paid_invoices=[
            InvoiceEvidence(
                invoice_id="in_2",
                status="paid",
                amount_due_minor=2900,
                amount_paid_minor=2900,
                subtotal_minor=2900,
                total_minor=2900,
                currency="USD",
            )
        ],
        renewal_invoices=[
            InvoiceEvidence(
                invoice_id="in_3",
                status="paid",
                amount_due_minor=2900,
                amount_paid_minor=2900,
                subtotal_minor=2900,
                total_minor=2900,
                currency="USD",
            )
        ],
        collected_at=datetime.now(UTC),
    )

    with (
        patch("app.services.execution_worker_service.StripeSandboxClient"),
        patch(
            "app.services.stripe_simulation_service.run_simulation",
            return_value=mocked_evidence,
        ),
    ):
        completed = execution_worker_service.process_next_job(
            fake_db, worker_id="worker-a"
        )

    assert completed is not None
    assert completed.status == "completed"
    assert completed.completed_at is not None
    assert completed.stripe_test_clock_id == "clock_test_1"
    assert completed.stripe_customer_id == "cus_test_1"
    assert completed.stripe_subscription_id == "sub_test_1"
    assert "simulation_evidence" in completed.input_snapshot

    exec_id = str(completed.id)
    fetched = client.get(f"/api/v1/executions/{exec_id}")
    assert fetched.status_code == 200
    assert fetched.json()["status"] == "completed"

    listed = client.get(f"/api/v1/test-suites/{approved_suite_id}/executions")
    assert listed.status_code == 200
    assert listed.json()["total"] == 1

    # Completed suite can be intentionally executed again.
    rerun = client.post(f"/api/v1/test-suites/{approved_suite_id}/executions")
    assert rerun.status_code == 202
    assert rerun.json()["id"] != exec_id


def test_worker_permanent_and_retryable_failures_and_unexpected_exception(
    fake_db: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify permanent errors fail immediately, transient errors retry, and unexpected errors never hang."""
    from app.core.config import settings
    from app.services import execution_worker_service

    monkeypatch.setattr(settings, "execution_job_max_attempts", 2)
    monkeypatch.setattr(settings, "execution_job_retry_base_seconds", 0.0)

    suite_id = _create_approved_suite(fake_db)
    resp = client.post(f"/api/v1/test-suites/{suite_id}/executions")
    assert resp.status_code == 202
    exec_id = UUID(resp.json()["id"])

    # 1. Transient error -> re-queued (attempt 1 of 2), no usage billed.
    with patch(
        "app.services.execution_worker_service.StripeSandboxClient",
        side_effect=StripeTransientError("Temporary Stripe 503"),
    ):
        after_transient = execution_worker_service.process_next_job(
            fake_db, worker_id="w1"
        )
    assert after_transient is not None
    assert after_transient.status == "queued"
    assert after_transient.current_stage == "retrying"
    assert len(fake_db.usage_events) == 0

    # 2. Unexpected exception on attempt 2 -> permanent failed, never stuck in running.
    with patch(
        "app.services.execution_worker_service.StripeSandboxClient",
        side_effect=RuntimeError("Unexpected crash"),
    ):
        after_crash = execution_worker_service.process_next_job(
            fake_db, worker_id="w2"
        )
    assert after_crash is not None
    assert after_crash.status == "failed"
    assert after_crash.error_message == "Unexpected crash"
    assert len(fake_db.usage_events) == 0

    # 3. Permanent StripeConfigError fails on attempt 1 without retry.
    resp2 = client.post(f"/api/v1/test-suites/{suite_id}/executions")
    assert resp2.status_code == 202
    with patch(
        "app.services.execution_worker_service.StripeSandboxClient",
        side_effect=StripeConfigError("STRIPE_SECRET_KEY is not configured."),
    ):
        after_config_err = execution_worker_service.process_next_job(
            fake_db, worker_id="w3"
        )
    assert after_config_err is not None
    assert after_config_err.status == "failed"
    assert after_config_err.attempt_count == 1
    assert after_config_err.error_message == "STRIPE_SECRET_KEY is not configured."


def test_expired_lease_recovery_and_checkpoint_reconciliation(
    fake_db: FakeSession,
) -> None:
    """Verify expired lease jobs are reclaimed and simulation resumes from checkpoint without duplicating Stripe resources."""
    from datetime import timedelta

    from app.integrations.stripe_client import StripeRequestError
    from app.services import execution_worker_service

    suite_id = _create_approved_suite(fake_db)
    resp = client.post(f"/api/v1/test-suites/{suite_id}/executions")
    assert resp.status_code == 202
    exec_id = UUID(resp.json()["id"])

    # Simulate a crashed worker that left a job running with an expired lease.
    job = next(iter(fake_db.execution_jobs.values()))
    job.status = "running"
    job.attempt_count = 1
    job.worker_id = "dead-worker"
    job.lease_expires_at = datetime.now(UTC) - timedelta(seconds=10)
    execution = fake_db.test_executions[exec_id]
    execution.status = "running"

    reclaimed = execution_worker_service.claim_next_job(fake_db, worker_id="new-worker")
    assert reclaimed is not None
    assert reclaimed.worker_id == "new-worker"
    assert reclaimed.attempt_count == 2

    # Checkpoint reconciliation: existing clock + subscription retrieves instead of creating duplicates.
    mock_client = MagicMock(spec=StripeSandboxClient)
    mock_client.retrieve_test_clock.return_value = SimpleNamespace(
        id="clock_cp", status="ready"
    )
    mock_client.retrieve_subscription.return_value = SimpleNamespace(id="sub_cp")
    inv_renewal = SimpleNamespace(
        id="in_ren_cp",
        status="paid",
        amount_due=2900,
        amount_paid=2900,
        subtotal=2900,
        total=2900,
        currency="usd",
        billing_reason="subscription_cycle",
        created=3000,
        livemode=False,
        lines=SimpleNamespace(data=[]),
    )
    mock_client.list_subscription_invoices.return_value = [inv_renewal]
    mock_client.retrieve_invoice.return_value = inv_renewal

    proposed = BillingConfiguration(
        currency="USD",
        recurring_price_minor=2900,
        billing_interval="month",
        trial_days=14,
        discount_enabled=False,
        discount_percent=0,
        discount_duration_months=0,
        tax_enabled=False,
        quantity=1,
    )
    checkpoint = {
        "test_clock_id": "clock_cp",
        "customer_id": "cus_cp",
        "product_id": "prod_cp",
        "price_id": "price_cp",
        "subscription_id": "sub_cp",
        "frozen_start": 1000,
        "initial_invoices": [
            {
                "invoice_id": "in_0",
                "status": "paid",
                "amount_due_minor": 0,
                "amount_paid_minor": 0,
                "subtotal_minor": 0,
                "total_minor": 0,
                "currency": "USD",
            }
        ],
        "first_paid_invoices": [
            {
                "invoice_id": "in_1",
                "status": "paid",
                "amount_due_minor": 2900,
                "amount_paid_minor": 2900,
                "subtotal_minor": 2900,
                "total_minor": 2900,
                "currency": "USD",
            }
        ],
    }
    resumed = run_simulation(
        mock_client,
        execution_id=exec_id,
        suite_name="CloudDesk",
        proposed_config=proposed,
        checkpoint=checkpoint,
    )
    mock_client.create_test_clock.assert_not_called()
    mock_client.create_customer.assert_not_called()
    mock_client.create_subscription.assert_not_called()
    assert resumed.test_clock_id == "clock_cp"
    assert resumed.renewal_invoices[0].invoice_id == "in_ren_cp"

    # Partial incomplete checkpoint fails safely rather than creating duplicates.
    with pytest.raises(StripeRequestError):
        run_simulation(
            mock_client,
            execution_id=exec_id,
            suite_name="CloudDesk",
            proposed_config=proposed,
            checkpoint={"test_clock_id": "clock_only"},
        )


def test_execution_status_transitions_and_worker_graceful_shutdown() -> None:
    """Verify lifecycle state transition rules and graceful worker start/stop."""
    import asyncio
    from app.services.execution_service import validate_execution_transition
    from app.services.execution_worker_service import ExecutionWorker

    validate_execution_transition("queued", "running")
    validate_execution_transition("running", "completed")
    validate_execution_transition("running", "queued")
    with pytest.raises(ValueError):
        validate_execution_transition("completed", "running")
    with pytest.raises(ValueError):
        validate_execution_transition("failed", "queued")

    async def _run() -> None:
        mock_factory = MagicMock()
        worker = ExecutionWorker(mock_factory)
        worker.start()
        assert worker.is_running is True
        await worker.stop(timeout_seconds=2.0)
        assert worker.is_running is False

    asyncio.run(_run())


def test_concurrent_execution_integrity_conflict_returns_409(
    fake_db: FakeSession,
) -> None:
    """Verify database IntegrityError during concurrent execution creation returns 409."""
    from sqlalchemy.exc import IntegrityError

    suite_id = _create_approved_suite(fake_db)
    with patch.object(
        fake_db,
        "commit",
        side_effect=IntegrityError("INSERT", {}, Exception("uq_test_executions_active_suite")),
    ):
        resp = client.post(f"/api/v1/test-suites/{suite_id}/executions")
    assert resp.status_code == 409
    assert fake_db.rolled_back is True


@pytest.mark.skipif(
    not __import__("os").getenv("TEST_DATABASE_URL"),
    reason="TEST_DATABASE_URL not set for live PostgreSQL execution concurrency test.",
)
def test_postgresql_concurrent_execution_creation_and_skip_locked() -> None:
    """PostgreSQL integration test: concurrent execution creation & atomic SKIP LOCKED claiming."""
    import os
    from concurrent.futures import ThreadPoolExecutor
    import threading
    from sqlalchemy import create_engine
    from sqlalchemy.orm import sessionmaker
    from app.db.base import Base
    from app.models.project import Project
    from app.models.test_scenario import TestScenario
    from app.models.test_suite import TestSuite
    from app.services import execution_service, execution_worker_service

    engine = create_engine(os.environ["TEST_DATABASE_URL"], pool_pre_ping=True)
    Base.metadata.create_all(engine)
    session_factory = sessionmaker(bind=engine, autoflush=False, autocommit=False)

    proj_id = uuid4()
    suite_id = uuid4()
    with session_factory() as db:
        db.add(Project(id=proj_id, name="PG Concurrency Project"))
        db.add(
            TestSuite(
                id=suite_id,
                project_id=proj_id,
                name="PG Concurrency Suite",
                billing_policy="Policy",
                status="approved",
                extracted_rules={"trial_days": 14},
                proposed_configuration={
                    "currency": "USD",
                    "recurring_price_minor": 2900,
                    "billing_interval": "month",
                    "trial_days": 14,
                    "discount_enabled": False,
                    "discount_percent": 0,
                    "discount_duration_months": 0,
                    "tax_enabled": False,
                    "quantity": 1,
                },
            )
        )
        for idx, s_type in enumerate(("free_trial", "first_paid_invoice", "subscription_renewal")):
            db.add(
                TestScenario(
                    test_suite_id=suite_id,
                    name=s_type,
                    scenario_type=s_type,
                    execution_order=idx,
                    parameters={},
                    expected_assertions={"amount_minor": 0},
                )
            )
        db.commit()

    barrier = threading.Barrier(3)

    def _enqueue() -> int:
        with session_factory() as db:
            barrier.wait(timeout=10)
            try:
                execution_service.execute_test_suite(db, suite_id)
                return 202
            except Exception as exc:
                return getattr(exc, "status_code", 500)

    try:
        with ThreadPoolExecutor(max_workers=3) as pool:
            codes = list(pool.map(lambda _: _enqueue(), range(3)))
        assert codes.count(202) == 1
        assert codes.count(409) == 2

        claim_barrier = threading.Barrier(2)

        def _claim(wid: str) -> str | None:
            with session_factory() as db:
                claim_barrier.wait(timeout=10)
                j = execution_worker_service.claim_next_job(db, worker_id=wid)
                return str(j.id) if j is not None else None

        with ThreadPoolExecutor(max_workers=2) as pool:
            claimed = list(pool.map(lambda i: _claim(f"pg-w-{i}"), range(2)))
        assert sum(1 for c in claimed if c is not None) == 1
    finally:
        with session_factory() as db:
            db.query(Project).filter(Project.id == proj_id).delete()
            db.commit()
        engine.dispose()


def test_simulation_uses_stripe_period_end_and_parent_subscription_shape() -> None:
    """Verify renewal uses actual Stripe current_period_end and extracts 2025+ parent subscription."""
    from app.services.stripe_simulation_service import (
        TRIAL_END_BUFFER_SECONDS,
        _to_invoice_evidence,
    )

    mock_client = MagicMock(spec=StripeSandboxClient)
    inv_2025 = SimpleNamespace(
        id="in_2025_shape",
        customer=SimpleNamespace(id="cus_obj_1"),
        subscription=None,
        parent=SimpleNamespace(
            subscription_details=SimpleNamespace(subscription="sub_2025_1")
        ),
        status="paid",
        amount_due=2900,
        amount_paid=2900,
        subtotal=2900,
        total=2900,
        currency="usd",
        billing_reason="subscription_cycle",
        created=5000,
        livemode=False,
        lines=SimpleNamespace(data=[]),
    )
    mock_client.retrieve_invoice.return_value = inv_2025
    evidence = _to_invoice_evidence(mock_client, "in_2025_shape")
    assert evidence.customer_id == "cus_obj_1"
    assert evidence.subscription_id == "sub_2025_1"

    # Verify renewal target uses Stripe subscription current_period_end instead of fixed 32 days.
    mock_client.reset_mock()
    mock_client.create_test_clock.return_value = SimpleNamespace(id="clock_p", livemode=False)
    mock_client.create_customer.return_value = SimpleNamespace(id="cus_p", livemode=False)
    mock_client.create_product.return_value = SimpleNamespace(id="prod_p", livemode=False)
    mock_client.create_recurring_price.return_value = SimpleNamespace(id="price_p", livemode=False)
    mock_client.create_subscription.return_value = SimpleNamespace(id="sub_p", livemode=False)
    mock_client.retrieve_test_clock.return_value = SimpleNamespace(id="clock_p", status="ready")

    custom_period_end = 2_000_000_000
    mock_client.retrieve_subscription.return_value = SimpleNamespace(
        id="sub_p",
        current_period_end=custom_period_end,
    )
    mock_client.list_subscription_invoices.return_value = []

    proposed = BillingConfiguration(
        currency="USD",
        recurring_price_minor=2900,
        billing_interval="month",
        trial_days=0,
        discount_enabled=False,
        discount_percent=0,
        discount_duration_months=0,
        tax_enabled=False,
        quantity=1,
    )
    with patch("app.services.stripe_simulation_service.time.time", return_value=1_997_500_000):
        run_simulation(
            mock_client,
            execution_id=uuid4(),
            suite_name="Period End Test",
            proposed_config=proposed,
        )

    mock_client.advance_test_clock.assert_called_once()
    assert (
        mock_client.advance_test_clock.call_args.kwargs["frozen_time"]
        == custom_period_end + TRIAL_END_BUFFER_SECONDS
    )
