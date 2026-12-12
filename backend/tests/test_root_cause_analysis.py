from collections.abc import Generator
from datetime import UTC, datetime
from unittest.mock import patch
from uuid import UUID

from fastapi.testclient import TestClient
import pytest

from app.api.dependencies import get_current_user
from app.db.session import get_db
from app.integrations.gemini_client import GeminiTransientError
from app.main import app
from app.schemas.auth import UserProfileResponse
from app.schemas.root_cause_analysis import (
    GeminiRootCauseAnalysisOutput,
    GeminiRootCauseFinding,
    GeminiSuggestedConfigChange,
)
from app.schemas.stripe_evidence import InvoiceEvidence, SimulationEvidence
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


def _execute_clouddesk(
    fake_db: FakeSession,
    *,
    first_paid_amount: int = 2900,
) -> tuple[str, str]:
    suite_id = _create_approved_suite(fake_db)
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
                invoice_id="in_trial_1",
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
                invoice_id="in_paid_1",
                customer_id="cus_1",
                subscription_id="sub_1",
                status="paid",
                amount_due_minor=first_paid_amount,
                amount_paid_minor=first_paid_amount,
                subtotal_minor=first_paid_amount,
                total_minor=first_paid_amount,
                currency="USD",
            )
        ],
        renewal_invoices=[
            InvoiceEvidence(
                invoice_id="in_renewal_1",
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
        collected_at=datetime.now(UTC),
    )

    resp = client.post(f"/api/v1/test-suites/{suite_id}/executions")
    assert resp.status_code == 202
    exec_id = resp.json()["id"]

    from uuid import UUID
    from app.services import execution_worker_service

    with (
        patch("app.services.execution_worker_service.StripeSandboxClient"),
        patch(
            "app.services.stripe_simulation_service.run_simulation",
            return_value=evidence,
        ),
    ):
        execution_worker_service.process_execution_by_id(fake_db, UUID(exec_id))
    return suite_id, exec_id


def _valid_gemini_output(failed_result_id: str) -> GeminiRootCauseAnalysisOutput:
    return GeminiRootCauseAnalysisOutput(
        analysis_outcome="complete",
        findings=[
            GeminiRootCauseFinding(
                related_result_ids=[failed_result_id],
                title="Missing first-paid-period promotional discount.",
                verified_discrepancy=(
                    "The first paid invoice exceeds the approved billing amount by $5.80."
                ),
                inferred_root_cause=(
                    "The approved policy requires a 20% first-month discount, but "
                    "proposed_configuration has discount_enabled set to false."
                ),
                confidence_level="high",
                confidence_reason=(
                    "Both the configuration snapshot and Stripe invoice total align."
                ),
                severity="high",
                affected_scenario="first_paid_invoice",
                evidence_references=[
                    f"result_id:{failed_result_id}",
                    "in_paid_1",
                    "proposed_configuration.discount_enabled",
                ],
                recommended_actions=[
                    "Enable the promotional discount in proposed_configuration.",
                    "Set discount_percent to 20 and discount_duration_months to 1.",
                ],
                suggested_configuration_changes=[
                    GeminiSuggestedConfigChange(
                        field="discount_enabled",
                        current_value="false",
                        suggested_value="true",
                        reason="Enable required promotional discount.",
                    ),
                    GeminiSuggestedConfigChange(
                        field="discount_percent",
                        current_value="0",
                        suggested_value="20",
                        reason="Apply 20% discount.",
                    ),
                    GeminiSuggestedConfigChange(
                        field="discount_duration_months",
                        current_value="0",
                        suggested_value="1",
                        reason="Restrict discount to first paid month.",
                    ),
                ],
                verification_steps=[
                    "Rerun simulation and confirm first_paid_invoice equals $23.20."
                ],
                assumptions=[],
                clarification_questions=[],
            )
        ],
        assumptions=[],
        clarification_questions=[],
    )


def test_successful_root_cause_analysis_idempotency_and_report(
    fake_db: FakeSession,
) -> None:
    """Verify analysis creation, evidence validation, idempotent reuse, and report extension."""
    _, exec_id = _execute_clouddesk(fake_db, first_paid_amount=2900)
    failed_result_id = next(
        str(r.id) for r in fake_db.test_results.values() if r.status == "fail"
    )

    with patch(
        "app.integrations.gemini_client.generate_root_cause_analysis",
        return_value=(_valid_gemini_output(failed_result_id), 850, 0),
    ) as mock_gemini:
        resp = client.post(f"/api/v1/executions/{exec_id}/analyses")

    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "completed"
    assert body["analysis_outcome"] == "complete"
    assert body["response_time_ms"] == 850
    assert len(body["findings"]) == 1
    finding = body["findings"][0]
    assert finding["confidence_level"] == "high"
    assert len(finding["suggested_configuration_changes"]) == 3
    assert finding["suggested_configuration_changes"][0]["suggested_value"] is True

    # Ensure no secret keys were sent in context.
    sent_context = mock_gemini.call_args.args[0]
    assert "sk_test_" not in str(sent_context)
    assert "gemini_api_key" not in str(sent_context)

    # Repeated call reuses completed analysis without calling Gemini again.
    with patch(
        "app.integrations.gemini_client.generate_root_cause_analysis",
    ) as mock_gemini_again:
        repeat = client.post(f"/api/v1/executions/{exec_id}/analyses")
    assert repeat.status_code == 200
    assert repeat.json()["analysis_id"] == body["analysis_id"]
    mock_gemini_again.assert_not_called()

    # Retrieval & listing endpoints.
    fetched = client.get(f"/api/v1/executions/{exec_id}/analyses/{body['analysis_id']}")
    assert fetched.status_code == 200
    listed = client.get(f"/api/v1/executions/{exec_id}/analyses")
    assert listed.status_code == 200
    assert len(listed.json()) == 1

    # Report includes analysis availability and latest_analysis.
    report = client.get(f"/api/v1/executions/{exec_id}/report").json()
    assert report["analysis_available"] is True
    assert report["latest_analysis"]["analysis_id"] == body["analysis_id"]
    assert report["financial_outcome"] == "failed"


def test_reject_fabricated_invoice_and_invalid_config_suggestions(
    fake_db: FakeSession,
) -> None:
    """Verify fabricated Stripe invoice IDs or invalid config suggestions are rejected."""
    _, exec_id = _execute_clouddesk(fake_db, first_paid_amount=2900)
    failed_result_id = next(
        str(r.id) for r in fake_db.test_results.values() if r.status == "fail"
    )

    fabricated = _valid_gemini_output(failed_result_id)
    fabricated.findings[0].evidence_references = ["in_fabricated_999"]

    with patch(
        "app.integrations.gemini_client.generate_root_cause_analysis",
        return_value=(fabricated, 500, 0),
    ):
        resp = client.post(f"/api/v1/executions/{exec_id}/analyses")
    assert resp.status_code == 502

    # Execution remains completed and financial report remains accessible.
    assert fake_db.test_executions[UUID(exec_id)].status == "completed"
    report = client.get(f"/api/v1/executions/{exec_id}/report")
    assert report.status_code == 200
    assert report.json()["financial_outcome"] == "failed"

    # Invalid suggested configuration (discount_enabled=True with discount_percent=0).
    bad_config = _valid_gemini_output(failed_result_id)
    bad_config.findings[0].suggested_configuration_changes = [
        GeminiSuggestedConfigChange(
            field="discount_enabled",
            current_value="false",
            suggested_value="true",
            reason="Invalid without percent.",
        )
    ]
    with patch(
        "app.integrations.gemini_client.generate_root_cause_analysis",
        return_value=(bad_config, 500, 0),
    ):
        resp_bad = client.post(f"/api/v1/executions/{exec_id}/analyses")
    assert resp_bad.status_code == 502


def test_all_pass_execution_skips_gemini(fake_db: FakeSession) -> None:
    """Verify all-pass executions return no_discrepancies without calling Gemini."""
    _, exec_id = _execute_clouddesk(fake_db, first_paid_amount=2320)

    with patch(
        "app.integrations.gemini_client.generate_root_cause_analysis"
    ) as mock_gemini:
        resp = client.post(f"/api/v1/executions/{exec_id}/analyses")

    assert resp.status_code == 200
    assert resp.json()["analysis_outcome"] == "no_discrepancies"
    assert resp.json()["findings"] == []
    mock_gemini.assert_not_called()


def test_incomplete_execution_and_concurrent_lock_and_gemini_failure(
    fake_db: FakeSession,
) -> None:
    """Verify incomplete executions return 409, concurrent locks 409, and Gemini errors 503."""
    _, exec_id = _execute_clouddesk(fake_db, first_paid_amount=2900)

    # Incomplete execution returns 409.
    fake_db.test_executions[UUID(exec_id)].status = "running"
    assert client.post(f"/api/v1/executions/{exec_id}/analyses").status_code == 409
    fake_db.test_executions[UUID(exec_id)].status = "completed"

    # Gemini failure returns 503 and preserves completed execution & report.
    with patch(
        "app.integrations.gemini_client.generate_root_cause_analysis",
        side_effect=GeminiTransientError("Timeout"),
    ):
        fail_resp = client.post(f"/api/v1/executions/{exec_id}/analyses")
    assert fail_resp.status_code == 503
    assert fake_db.test_executions[UUID(exec_id)].status == "completed"
    assert client.get(f"/api/v1/executions/{exec_id}/report").status_code == 200

    # Concurrent lock returns 409.
    from app.services.root_cause_analysis_service import _get_analysis_lock

    lock = _get_analysis_lock(UUID(exec_id))
    assert lock.acquire(blocking=False)
    try:
        conflict = client.post(f"/api/v1/executions/{exec_id}/analyses")
    finally:
        lock.release()
    assert conflict.status_code == 409
