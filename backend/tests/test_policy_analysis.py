from collections.abc import Generator
import json
from typing import Any
from unittest.mock import MagicMock, patch
from uuid import UUID

from fastapi.testclient import TestClient
from google.genai import errors
import pytest

from app.api.dependencies import get_current_user
from app.db.session import get_db
from app.integrations.gemini_client import (
    GeminiAuthError,
    GeminiConfigError,
    GeminiRateLimitError,
    GeminiResponseError,
    GeminiTransientError,
    extract_billing_policy,
)
from app.main import app
from app.schemas.auth import UserProfileResponse
from app.schemas.billing_policy import (
    BillingPolicyExtractionResult,
    ExtractedBillingRules,
)
from tests.test_projects_and_suites import FakeSession, _demo_suite_payload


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


def _create_demo_suite() -> tuple[str, str, dict[str, Any]]:
    project_id = client.post("/api/v1/projects", json={"name": "CloudDesk SaaS"}).json()["id"]
    payload = _demo_suite_payload()
    suite = client.post(
        f"/api/v1/projects/{project_id}/test-suites",
        json=payload,
    ).json()
    return project_id, suite["id"], payload["proposed_configuration"]


def test_billing_interval_normalization_and_minor_units() -> None:
    """Verify monthly interval variants normalize to 'month' and amounts are ints."""
    rules = ExtractedBillingRules(
        currency="usd",
        recurring_price_minor=2900,
        billing_interval="Monthly",
        trial_days=14,
        first_paid_month_discount_percent=20,
        discount_duration_months=1,
        renewal_price_minor=2900,
        tax_enabled=False,
        quantity=1,
    )
    assert rules.currency == "USD"
    assert rules.billing_interval == "month"
    assert isinstance(rules.recurring_price_minor, int)


def test_successful_policy_extraction_and_persistence(fake_db: FakeSession) -> None:
    """Verify /analyze extracts rules, persists them, and preserves proposed_configuration."""
    _, suite_id, original_config = _create_demo_suite()

    mocked_result = BillingPolicyExtractionResult(
        analysis_status="complete",
        rules=ExtractedBillingRules(
            currency="USD",
            recurring_price_minor=2900,
            billing_interval="month",
            trial_days=14,
            first_paid_month_discount_percent=20,
            discount_duration_months=1,
            renewal_price_minor=2900,
            tax_enabled=False,
            quantity=1,
        ),
        assumptions=[],
        clarification_questions=[],
        unsupported_requirements=[],
    )

    with patch(
        "app.integrations.gemini_client.extract_billing_policy",
        return_value=mocked_result,
    ) as mock_extract:
        resp = client.post(f"/api/v1/test-suites/{suite_id}/analyze")

    assert resp.status_code == 200
    body = resp.json()
    assert body["test_suite_id"] == suite_id
    assert body["test_suite_status"] == "ready_for_review"
    assert body["analysis"]["analysis_status"] == "complete"
    assert body["analysis"]["rules"]["recurring_price_minor"] == 2900
    assert body["analysis"]["rules"]["first_paid_month_discount_percent"] == 20

    # Ensure proposed_configuration was NOT sent to Gemini and remains unchanged.
    mock_extract.assert_called_once()
    assert "discount_enabled" not in mock_extract.call_args.args[0]

    fetched = client.get(f"/api/v1/test-suites/{suite_id}").json()
    assert fetched["status"] == "ready_for_review"
    assert fetched["extracted_rules"]["rules"]["recurring_price_minor"] == 2900
    assert fetched["proposed_configuration"] == original_config
    assert fetched["proposed_configuration"]["discount_enabled"] is False


def test_missing_pricing_and_contradictory_requirements_need_clarification(
    fake_db: FakeSession,
) -> None:
    """Verify missing or contradictory policies transition to needs_clarification."""
    _, suite_id, _ = _create_demo_suite()

    incomplete_result = BillingPolicyExtractionResult(
        analysis_status="complete",
        rules=ExtractedBillingRules(
            currency="USD",
            recurring_price_minor=None,
            billing_interval="month",
            trial_days=14,
            first_paid_month_discount_percent=0,
            discount_duration_months=0,
            renewal_price_minor=None,
            tax_enabled=False,
            quantity=1,
        ),
        clarification_questions=["The policy states both $29 and $39; which applies?"],
    )

    with patch(
        "app.integrations.gemini_client.extract_billing_policy",
        return_value=incomplete_result,
    ):
        resp = client.post(f"/api/v1/test-suites/{suite_id}/analyze")

    assert resp.status_code == 200
    body = resp.json()
    assert body["test_suite_status"] == "needs_clarification"
    assert body["analysis"]["analysis_status"] == "needs_clarification"
    assert len(body["analysis"]["clarification_questions"]) >= 2


def test_unsupported_billing_configuration_prevented_from_approval(
    fake_db: FakeSession,
) -> None:
    """Verify unsupported rules (e.g. EUR, tax, quantity>1) are flagged and not ready_for_review."""
    _, suite_id, _ = _create_demo_suite()

    unsupported_result = BillingPolicyExtractionResult(
        analysis_status="complete",
        rules=ExtractedBillingRules(
            currency="EUR",
            recurring_price_minor=2900,
            billing_interval="month",
            trial_days=0,
            first_paid_month_discount_percent=0,
            discount_duration_months=0,
            renewal_price_minor=2900,
            tax_enabled=True,
            quantity=3,
        ),
    )

    with patch(
        "app.integrations.gemini_client.extract_billing_policy",
        return_value=unsupported_result,
    ):
        resp = client.post(f"/api/v1/test-suites/{suite_id}/analyze")

    assert resp.status_code == 200
    body = resp.json()
    assert body["test_suite_status"] == "needs_clarification"
    assert body["analysis"]["analysis_status"] == "unsupported"
    assert len(body["analysis"]["unsupported_requirements"]) >= 3


def test_duplicate_and_approved_analysis_requests_rejected(fake_db: FakeSession) -> None:
    """Verify concurrent analyzing or already-approved suites return HTTP 409."""
    _, suite_id, _ = _create_demo_suite()

    fake_db.test_suites[UUID(suite_id)].status = "analyzing"
    resp_analyzing = client.post(f"/api/v1/test-suites/{suite_id}/analyze")
    assert resp_analyzing.status_code == 409

    fake_db.test_suites[UUID(suite_id)].status = "approved"
    resp_approved = client.post(f"/api/v1/test-suites/{suite_id}/analyze")
    assert resp_approved.status_code == 409


def test_reanalysis_after_clarification_clears_old_analysis(fake_db: FakeSession) -> None:
    """Verify editing a needs_clarification suite resets to draft and clears prior rules."""
    _, suite_id, _ = _create_demo_suite()

    needs_clarification = BillingPolicyExtractionResult(
        analysis_status="needs_clarification",
        rules=ExtractedBillingRules(currency="USD"),
        clarification_questions=["What is the monthly price?"],
    )
    with patch(
        "app.integrations.gemini_client.extract_billing_policy",
        return_value=needs_clarification,
    ):
        first_resp = client.post(f"/api/v1/test-suites/{suite_id}/analyze")
    assert first_resp.json()["test_suite_status"] == "needs_clarification"

    patch_resp = client.patch(
        f"/api/v1/test-suites/{suite_id}",
        json={"billing_policy": "Updated unambiguous policy: $29/month USD, 1 unit, no tax."},
    )
    assert patch_resp.status_code == 200
    patched = patch_resp.json()
    assert patched["status"] == "draft"
    assert patched["extracted_rules"] is None
    assert patched["clarification_questions"] is None


def test_gemini_failure_sets_suite_failed_and_returns_safe_error(
    fake_db: FakeSession,
) -> None:
    """Verify Gemini errors transition suite to failed and never leak secrets."""
    _, suite_id, _ = _create_demo_suite()

    with patch(
        "app.integrations.gemini_client.extract_billing_policy",
        side_effect=GeminiResponseError("Invalid structured output."),
    ):
        resp = client.post(f"/api/v1/test-suites/{suite_id}/analyze")

    assert resp.status_code == 502
    assert fake_db.test_suites[UUID(suite_id)].status == "failed"

    with patch(
        "app.integrations.gemini_client.extract_billing_policy",
        side_effect=GeminiConfigError("GEMINI_API_KEY is not configured."),
    ):
        resp_cfg = client.post(f"/api/v1/test-suites/{suite_id}/analyze")
    assert resp_cfg.status_code == 503
    assert fake_db.test_suites[UUID(suite_id)].status == "failed"


def test_gemini_client_retries_transient_errors_and_not_auth_errors() -> None:
    """Verify bounded retries on 429/503/timeout, and no retry on 401/invalid output."""
    with pytest.raises(GeminiConfigError):
        extract_billing_policy("policy", api_key="")

    mock_client = MagicMock()
    mock_client.models.generate_content.side_effect = errors.APIError(
        code=401, response_json={"error": {"message": "invalid key"}}
    )
    with patch("app.integrations.gemini_client.genai.Client", return_value=mock_client):
        with pytest.raises(GeminiAuthError):
            extract_billing_policy("policy", api_key="bad-key", max_retries=2)
    assert mock_client.models.generate_content.call_count == 1

    mock_client.reset_mock()
    mock_client.models.generate_content.side_effect = errors.APIError(
        code=503, response_json={"error": {"message": "unavailable"}}
    )
    with (
        patch("app.integrations.gemini_client.genai.Client", return_value=mock_client),
        patch("app.integrations.gemini_client.time.sleep") as mock_sleep,
    ):
        with pytest.raises(GeminiTransientError):
            extract_billing_policy("policy", api_key="test-key", max_retries=2)
    assert mock_client.models.generate_content.call_count == 3
    assert mock_sleep.call_count == 2

    mock_client.reset_mock()
    mock_client.models.generate_content.side_effect = errors.APIError(
        code=429, response_json={"error": {"message": "rate limit"}}
    )
    with (
        patch("app.integrations.gemini_client.genai.Client", return_value=mock_client),
        patch("app.integrations.gemini_client.time.sleep"),
    ):
        with pytest.raises(GeminiRateLimitError):
            extract_billing_policy("policy", api_key="test-key", max_retries=1)
    assert mock_client.models.generate_content.call_count == 2

    mock_client.reset_mock()
    bad_response = MagicMock()
    bad_response.text = json.dumps({"analysis_status": "invalid_status"})
    mock_client.models.generate_content.side_effect = None
    mock_client.models.generate_content.return_value = bad_response
    with patch("app.integrations.gemini_client.genai.Client", return_value=mock_client):
        with pytest.raises(GeminiResponseError):
            extract_billing_policy("policy", api_key="test-key", max_retries=2)
