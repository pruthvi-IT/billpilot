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


def test_execute_test_suite_api_and_evidence_persistence(fake_db: FakeSession) -> None:
    """Verify execution requires approved suite, persists evidence, and stays running."""
    ready_suite_id = _create_ready_suite(fake_db)
    unapproved = client.post(f"/api/v1/test-suites/{ready_suite_id}/executions")
    assert unapproved.status_code == 409

    approved_suite_id = _create_approved_suite(fake_db)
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
        patch("app.services.execution_service.StripeSandboxClient"),
        patch(
            "app.services.stripe_simulation_service.run_simulation",
            return_value=mocked_evidence,
        ),
    ):
        resp = client.post(f"/api/v1/test-suites/{approved_suite_id}/executions")

    assert resp.status_code == 201
    body = resp.json()
    assert body["status"] == "completed"
    assert body["completed_at"] is not None
    assert body["stripe_test_clock_id"] == "clock_test_1"
    assert body["stripe_customer_id"] == "cus_test_1"
    assert body["stripe_subscription_id"] == "sub_test_1"
    assert "simulation_evidence" in body["input_snapshot"]

    exec_id = body["id"]
    fetched = client.get(f"/api/v1/executions/{exec_id}")
    assert fetched.status_code == 200
    assert fetched.json()["id"] == exec_id

    listed = client.get(f"/api/v1/test-suites/{approved_suite_id}/executions")
    assert listed.status_code == 200
    assert listed.json()["total"] == 1


def test_execution_failure_sets_failed_status(fake_db: FakeSession) -> None:
    """Verify Stripe errors set execution status to failed and return 503."""
    approved_suite_id = _create_approved_suite(fake_db)

    with patch(
        "app.services.execution_service.StripeSandboxClient",
        side_effect=StripeConfigError("STRIPE_SECRET_KEY is not configured."),
    ):
        resp = client.post(f"/api/v1/test-suites/{approved_suite_id}/executions")

    assert resp.status_code == 503
    executions = list(fake_db.test_executions.values())
    assert len(executions) == 1
    assert executions[0].status == "failed"
    assert executions[0].error_message == "STRIPE_SECRET_KEY is not configured."


def test_duplicate_concurrent_execution_rejected(fake_db: FakeSession) -> None:
    """Verify concurrent execution requests for the same suite return HTTP 409."""
    from app.services.execution_service import _get_execution_lock

    approved_suite_id = _create_approved_suite(fake_db)
    lock = _get_execution_lock(UUID(approved_suite_id))
    assert lock.acquire(blocking=False)
    try:
        resp = client.post(f"/api/v1/test-suites/{approved_suite_id}/executions")
    finally:
        lock.release()

    assert resp.status_code == 409
