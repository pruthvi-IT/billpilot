from collections.abc import Generator
from datetime import UTC, datetime
from unittest.mock import patch
from uuid import UUID

from fastapi.testclient import TestClient
import pytest

from app.api.dependencies import get_current_user
from app.db.session import get_db
from app.main import app
from app.schemas.auth import UserProfileResponse
from app.schemas.stripe_evidence import InvoiceEvidence, SimulationEvidence
from app.services.financial_assertion_engine import (
    ExpectedAssertionInput,
    InvoiceEvidenceInput,
    evaluate_assertion,
    summarize_evaluations,
)
from tests.test_projects_and_suites import FakeSession
from tests.test_stripe_simulation import _create_approved_suite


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


def _expected(
    scenario_type: str = "first_paid_invoice",
    amount: int = 2320,
    currency: str = "USD",
) -> ExpectedAssertionInput:
    return ExpectedAssertionInput(
        scenario_id="11111111-1111-1111-1111-111111111111",
        scenario_type=scenario_type,
        scenario_name="Test Scenario",
        assertion_key=f"{scenario_type}_invoice_amount",
        expected_amount_minor=amount,
        currency=currency,
    )


def _invoice(
    *,
    invoice_id: str = "in_1",
    status: str = "paid",
    total_minor: int = 2900,
    currency: str = "USD",
    livemode: bool = False,
    customer_id: str = "cus_1",
    subscription_id: str = "sub_1",
) -> InvoiceEvidenceInput:
    return InvoiceEvidenceInput(
        invoice_id=invoice_id,
        status=status,
        total_minor=total_minor,
        amount_due_minor=total_minor,
        amount_paid_minor=total_minor if status == "paid" else 0,
        currency=currency,
        livemode=livemode,
        customer_id=customer_id,
        subscription_id=subscription_id,
    )


def test_engine_pass_and_overbilling_and_underbilling() -> None:
    """Verify PASS, FAIL (overbilling), and FAIL (underbilling) classifications."""
    pass_eval = evaluate_assertion(
        _expected("subscription_renewal", 2900),
        [_invoice(total_minor=2900)],
        expected_customer_id="cus_1",
        expected_subscription_id="sub_1",
        simulation_livemode=False,
    )
    assert pass_eval.status == "pass"
    assert pass_eval.difference_amount_minor == 0
    assert "$29.00" in pass_eval.explanation

    over_eval = evaluate_assertion(
        _expected("first_paid_invoice", 2320),
        [_invoice(total_minor=2900)],
        expected_customer_id="cus_1",
        expected_subscription_id="sub_1",
        simulation_livemode=False,
    )
    assert over_eval.status == "fail"
    assert over_eval.discrepancy_type == "overbilling"
    assert over_eval.difference_amount_minor == 580
    assert "$23.20" in over_eval.explanation
    assert "$29.00" in over_eval.explanation
    assert "$5.80" in over_eval.explanation

    under_eval = evaluate_assertion(
        _expected("subscription_renewal", 2900),
        [_invoice(total_minor=2000)],
        expected_customer_id="cus_1",
        expected_subscription_id="sub_1",
        simulation_livemode=False,
    )
    assert under_eval.status == "fail"
    assert under_eval.discrepancy_type == "underbilling"
    assert under_eval.difference_amount_minor == -900


def test_engine_rejects_missing_draft_currency_mismatch_and_ambiguous() -> None:
    """Verify missing, draft, currency-mismatched, and ambiguous evidence produce ERROR."""
    missing = evaluate_assertion(
        _expected("free_trial", 0),
        [],
        expected_customer_id="cus_1",
        expected_subscription_id="sub_1",
        simulation_livemode=False,
    )
    assert missing.status == "error"

    draft = evaluate_assertion(
        _expected("first_paid_invoice", 2320),
        [_invoice(status="draft", total_minor=2320)],
        expected_customer_id="cus_1",
        expected_subscription_id="sub_1",
        simulation_livemode=False,
    )
    assert draft.status == "error"

    wrong_currency = evaluate_assertion(
        _expected("first_paid_invoice", 2320),
        [_invoice(currency="EUR", total_minor=2320)],
        expected_customer_id="cus_1",
        expected_subscription_id="sub_1",
        simulation_livemode=False,
    )
    assert wrong_currency.status == "error"

    ambiguous = evaluate_assertion(
        _expected("first_paid_invoice", 2320),
        [_invoice(invoice_id="in_1"), _invoice(invoice_id="in_2")],
        expected_customer_id="cus_1",
        expected_subscription_id="sub_1",
        simulation_livemode=False,
    )
    assert ambiguous.status == "error"


def test_summarize_evaluations_avoids_double_counting() -> None:
    """Verify summary outcome rules and deduplication by stripe_invoice_id."""
    e1 = evaluate_assertion(
        _expected("first_paid_invoice", 2320),
        [_invoice(invoice_id="in_shared", total_minor=2900)],
        expected_customer_id="cus_1",
        expected_subscription_id="sub_1",
        simulation_livemode=False,
    )
    e2 = evaluate_assertion(
        _expected("first_paid_invoice", 2320),
        [_invoice(invoice_id="in_shared", total_minor=2900)],
        expected_customer_id="cus_1",
        expected_subscription_id="sub_1",
        simulation_livemode=False,
    )
    exec_status, outcome, over, under = summarize_evaluations([e1, e2])
    assert exec_status == "completed"
    assert outcome == "failed"
    assert over == 580
    assert under == 0


def test_clouddesk_execution_verification_and_report_api(fake_db: FakeSession) -> None:
    """Verify end-to-end CloudDesk verification detects $5.80 overbilling and is idempotent."""
    approved_suite_id = _create_approved_suite(fake_db)
    evidence = SimulationEvidence(
        livemode=False,
        test_clock_id="clock_1",
        customer_id="cus_1",
        product_id="prod_1",
        price_id="price_1",
        coupon_id=None,
        subscription_id="sub_1",
        initial_invoices=[
            InvoiceEvidence(
                invoice_id="in_trial",
                customer_id="cus_1",
                subscription_id="sub_1",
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
                invoice_id="in_paid",
                customer_id="cus_1",
                subscription_id="sub_1",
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
                invoice_id="in_renewal",
                customer_id="cus_1",
                subscription_id="sub_1",
                status="open",
                amount_due_minor=2900,
                amount_paid_minor=0,
                subtotal_minor=2900,
                total_minor=2900,
                currency="USD",
            )
        ],
        collected_at=datetime.now(UTC),
    )

    exec_resp = client.post(f"/api/v1/test-suites/{approved_suite_id}/executions")
    assert exec_resp.status_code == 202
    exec_id = exec_resp.json()["id"]

    from app.services import execution_worker_service

    with (
        patch("app.services.execution_worker_service.StripeSandboxClient"),
        patch(
            "app.services.stripe_simulation_service.run_simulation",
            return_value=evidence,
        ),
    ):
        execution_worker_service.process_execution_by_id(fake_db, UUID(exec_id))

    report_resp = client.get(f"/api/v1/executions/{exec_id}/report")
    assert report_resp.status_code == 200
    report = report_resp.json()
    assert report["execution_status"] == "completed"
    assert report["financial_outcome"] == "failed"
    assert report["total_assertions"] == 3
    assert report["passed_assertions"] == 2
    assert report["failed_assertions"] == 1
    assert report["error_assertions"] == 0
    assert report["total_overbilling_minor"] == 580
    assert report["total_underbilling_minor"] == 0

    # Idempotent re-verification does not duplicate results.
    verify_again = client.post(f"/api/v1/executions/{exec_id}/verify")
    assert verify_again.status_code == 200
    assert len(fake_db.test_results) == 3

    # Concurrent verification lock returns 409.
    from app.services.financial_verification_service import _get_verification_lock

    lock = _get_verification_lock(UUID(exec_id))
    assert lock.acquire(blocking=False)
    try:
        conflict = client.post(f"/api/v1/executions/{exec_id}/verify")
    finally:
        lock.release()
    assert conflict.status_code == 409


def test_queued_execution_report_shows_pending_outcome(fake_db: FakeSession) -> None:
    """Verify queued executions report financial_outcome='pending' rather than 'inconclusive'."""
    suite_id = _create_approved_suite(fake_db)
    exec_resp = client.post(f"/api/v1/test-suites/{suite_id}/executions")
    assert exec_resp.status_code == 202
    exec_id = exec_resp.json()["id"]

    report = client.get(f"/api/v1/executions/{exec_id}/report").json()
    assert report["execution_status"] == "queued"
    assert report["financial_outcome"] == "pending"
