from collections.abc import Generator
from types import SimpleNamespace
from unittest.mock import MagicMock, patch
from uuid import UUID

from fastapi.testclient import TestClient
import pytest

from app.api.dependencies import get_current_user
from app.core.config import settings
from app.db.session import get_db
from app.integrations.stripe_client import StripeTransientError
from app.main import app
from app.schemas.auth import UserProfileResponse
from tests.test_projects_and_suites import FakeSession
from tests.test_root_cause_analysis import _execute_clouddesk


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


def test_validate_billing_configuration_success_and_rejects_simulation_resources(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify billing config validator checks meter, price, customer, and subscription."""
    monkeypatch.setattr(settings, "stripe_billing_meter_id", "mtr_123")
    monkeypatch.setattr(settings, "stripe_billing_price_id", "price_123")
    monkeypatch.setattr(settings, "stripe_billing_customer_id", "cus_paying_1")
    monkeypatch.setattr(settings, "stripe_billing_subscription_id", "sub_paying_1")

    mock_client = MagicMock()
    mock_client.retrieve_billing_meter.return_value = SimpleNamespace(
        id="mtr_123",
        livemode=False,
        status="active",
        event_name="billingcrash_completed_test_suites",
        default_aggregation=SimpleNamespace(formula="sum"),
    )
    mock_client.retrieve_price.return_value = SimpleNamespace(
        id="price_123",
        livemode=False,
        active=True,
        currency="usd",
        unit_amount=200,
        recurring=SimpleNamespace(
            usage_type="metered", interval="month", meter="mtr_123"
        ),
    )
    mock_client.retrieve_customer.return_value = SimpleNamespace(
        id="cus_paying_1",
        livemode=False,
        deleted=False,
        test_clock=None,
        metadata={},
    )
    mock_client.retrieve_subscription.return_value = SimpleNamespace(
        id="sub_paying_1",
        livemode=False,
        customer="cus_paying_1",
        status="active",
        metadata={},
        items=SimpleNamespace(
            data=[SimpleNamespace(price=SimpleNamespace(id="price_123"))]
        ),
    )

    from app.services.billing_account_service import validate_billing_configuration

    result = validate_billing_configuration(client=mock_client)
    assert result.valid is True
    assert all(c.passed for c in result.checks)

    # Reject simulation customer with test_clock.
    mock_client.retrieve_customer.return_value = SimpleNamespace(
        id="cus_sim",
        livemode=False,
        deleted=False,
        test_clock="clock_1",
        metadata={"billpilot_execution_id": "exec_1"},
    )
    bad = validate_billing_configuration(client=mock_client)
    assert bad.valid is False
    assert any(c.name == "billing_customer" and not c.passed for c in bad.checks)


def test_usage_event_recorded_pending_when_reporting_disabled(
    fake_db: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify completed execution creates pending UsageEvent when reporting is disabled."""
    monkeypatch.setattr(settings, "billing_usage_reporting_enabled", False)
    monkeypatch.setattr(settings, "stripe_billing_customer_id", "cus_paying_1")

    _, exec_id = _execute_clouddesk(fake_db, first_paid_amount=2900)
    assert len(fake_db.usage_events) == 1
    event = next(iter(fake_db.usage_events.values()))
    assert event.status == "pending"
    assert event.meter_event_name == "billingcrash_completed_test_suites"
    assert event.unit_price_minor == 200
    assert event.quantity == 1
    assert event.currency == "USD"

    usage_resp = client.get(f"/api/v1/billing/executions/{exec_id}/usage")
    assert usage_resp.status_code == 200
    assert usage_resp.json()["status"] == "pending"


def test_usage_reporting_enabled_idempotency_and_failure_isolation(
    fake_db: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify meter event reporting, duplicate prevention, and failure retry."""
    monkeypatch.setattr(settings, "billing_usage_reporting_enabled", False)
    monkeypatch.setattr(settings, "stripe_billing_customer_id", "cus_paying_1")

    _, exec_id = _execute_clouddesk(fake_db, first_paid_amount=2900)

    # Enable reporting and simulate transient Stripe failure first.
    monkeypatch.setattr(settings, "billing_usage_reporting_enabled", True)
    mock_client = MagicMock()
    mock_client.create_meter_event.side_effect = StripeTransientError("Stripe timeout")
    with patch(
        "app.services.usage_billing_service.StripeSandboxClient",
        return_value=mock_client,
    ):
        fail_resp = client.post(f"/api/v1/billing/executions/{exec_id}/report-usage")
    assert fail_resp.status_code == 200
    assert fail_resp.json()["status"] == "failed"
    assert fail_resp.json()["retry_count"] == 1
    assert fake_db.test_executions[UUID(exec_id)].status == "completed"

    # Retry succeeds and marks reported.
    mock_client.reset_mock()
    mock_client.create_meter_event.side_effect = None
    mock_client.create_meter_event.return_value = SimpleNamespace(identifier="ok")
    with patch(
        "app.services.usage_billing_service.StripeSandboxClient",
        return_value=mock_client,
    ):
        ok_resp = client.post(f"/api/v1/billing/executions/{exec_id}/report-usage")
    assert ok_resp.status_code == 200
    assert ok_resp.json()["status"] == "reported"
    mock_client.create_meter_event.assert_called_once()

    # Duplicate call does not emit a second Stripe meter event.
    mock_client.reset_mock()
    with patch(
        "app.services.usage_billing_service.StripeSandboxClient",
        return_value=mock_client,
    ):
        dup_resp = client.post(f"/api/v1/billing/executions/{exec_id}/report-usage")
    assert dup_resp.status_code == 200
    assert dup_resp.json()["status"] == "reported"
    mock_client.create_meter_event.assert_not_called()

    summary = client.get("/api/v1/billing/usage").json()
    assert summary["total_events"] == 1
    assert summary["reported_count"] == 1
    assert summary["total_reported_amount_minor"] == 200


def test_ineligible_executions_not_billed(fake_db: FakeSession) -> None:
    """Verify running, failed, or cancelled executions are rejected for billing."""
    _, exec_id = _execute_clouddesk(fake_db, first_paid_amount=2900)
    fake_db.test_executions[UUID(exec_id)].status = "failed"
    resp = client.post(f"/api/v1/billing/executions/{exec_id}/report-usage")
    assert resp.status_code == 409


def test_billing_invoice_preview_endpoint(
    fake_db: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify upcoming Stripe invoice preview returns metered amount."""
    monkeypatch.setattr(settings, "stripe_billing_customer_id", "cus_paying_1")
    monkeypatch.setattr(settings, "stripe_billing_subscription_id", "sub_paying_1")

    mock_client = MagicMock()
    mock_client.retrieve_upcoming_invoice_preview.return_value = SimpleNamespace(
        currency="usd",
        amount_due=200,
        subtotal=200,
        total=200,
        period_start=1000,
        period_end=2000,
        lines=SimpleNamespace(
            data=[
                SimpleNamespace(
                    description="1 × BillingCrash AI",
                    quantity=1,
                    amount=200,
                    currency="usd",
                )
            ]
        ),
    )
    with patch(
        "app.services.billing_account_service.StripeSandboxClient",
        return_value=mock_client,
    ):
        resp = client.get("/api/v1/billing/invoice-preview")

    assert resp.status_code == 200
    body = resp.json()
    assert body["amount_due_minor"] == 200
    assert body["currency"] == "USD"
    assert len(body["lines"]) == 1


def test_usage_billing_concurrent_integrity_conflict_returns_existing(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify IntegrityError on concurrent UsageEvent insert rolls back and returns existing event."""
    from datetime import UTC, datetime
    from uuid import uuid4
    from sqlalchemy.exc import IntegrityError
    from sqlalchemy.orm import Session
    from app.models.test_execution import TestExecution
    from app.models.test_result import TestResult
    from app.models.usage_event import UsageEvent
    from app.services import usage_billing_service

    monkeypatch.setattr(settings, "billing_usage_reporting_enabled", False)
    exec_id = uuid4()
    execution = TestExecution(
        id=exec_id,
        test_suite_id=uuid4(),
        status="completed",
        input_snapshot={"simulation_evidence": {"test_clock_id": "clock_1"}},
    )
    result = TestResult(
        id=uuid4(),
        execution_id=exec_id,
        scenario_id=uuid4(),
        assertion_key="free_trial_invoice_amount",
        status="pass",
        currency="USD",
    )
    existing_usage = UsageEvent(
        id=uuid4(),
        execution_id=exec_id,
        stripe_customer_id="cus_paying_1",
        stripe_event_identifier=f"billpilot_exec_{exec_id}",
        meter_event_name="billingcrash_completed_test_suites",
        quantity=1,
        unit_price_minor=200,
        currency="USD",
        status="reported",
        retry_count=0,
        reported_at=datetime.now(UTC),
    )

    mock_db = MagicMock(spec=Session)
    mock_db.get.return_value = execution
    mock_db.scalars.return_value.all.return_value = [result]
    mock_db.scalar.side_effect = [None, existing_usage]
    mock_db.commit.side_effect = IntegrityError("INSERT", {}, Exception("UniqueViolation"))

    event = usage_billing_service.record_and_report_usage_for_execution(mock_db, exec_id)
    mock_db.rollback.assert_called_once()
    assert event is existing_usage
