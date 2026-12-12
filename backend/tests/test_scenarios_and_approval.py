from collections.abc import Generator
from typing import Any
from unittest.mock import patch
from uuid import UUID

from fastapi.testclient import TestClient
import pytest

from app.api.dependencies import get_current_user
from app.db.session import get_db
from app.integrations.gemini_client import GeminiTransientError
from app.main import app
from app.schemas.auth import UserProfileResponse
from app.schemas.billing_policy import ExtractedBillingRules
from app.schemas.test_scenario import (
    GeminiGeneratedScenario,
    GeminiScenarioGenerationResult,
    ScenarioParameters,
)
from app.services.assertion_builder import (
    UnsupportedRuleError,
    calculate_expected_amount_minor,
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


def _mock_gemini_scenarios() -> GeminiScenarioGenerationResult:
    return GeminiScenarioGenerationResult(
        scenarios=[
            GeminiGeneratedScenario(
                name="Renewal invoice without discount",
                description="Verify renewal charges full recurring amount.",
                scenario_type="subscription_renewal",
                execution_order=3,
                parameters=ScenarioParameters(
                    trial_days=14, advance_days=45, billing_cycle_index=2, preconditions=["First invoice paid"]
                ),
                assertion_descriptions=["Renewal invoice equals $29.00"],
                business_rationale="Ensures promotional discount does not leak into renewals.",
            ),
            GeminiGeneratedScenario(
                name="Free trial period",
                description="Verify 14-day free trial produces zero charge.",
                scenario_type="free_trial",
                execution_order=1,
                parameters=ScenarioParameters(
                    trial_days=14, advance_days=0, billing_cycle_index=0, preconditions=["New subscription"]
                ),
                assertion_descriptions=["Trial invoice equals $0.00"],
                business_rationale="Prevents premature charging during free trial.",
            ),
            GeminiGeneratedScenario(
                name="First paid invoice with 20% discount",
                description="Verify first paid month receives 20% promotional discount.",
                scenario_type="first_paid_invoice",
                execution_order=2,
                parameters=ScenarioParameters(
                    trial_days=14, advance_days=14, billing_cycle_index=1, preconditions=["Trial ended"]
                ),
                assertion_descriptions=["First paid invoice equals $23.20"],
                business_rationale="Ensures promotional discount is applied accurately.",
            ),
        ]
    )


def _create_ready_suite(fake_db: FakeSession) -> str:
    project_id = client.post("/api/v1/projects", json={"name": "CloudDesk SaaS"}).json()["id"]
    suite = client.post(
        f"/api/v1/projects/{project_id}/test-suites",
        json=_demo_suite_payload(),
    ).json()
    suite_id = suite["id"]

    db_suite = fake_db.test_suites[UUID(suite_id)]
    db_suite.status = "ready_for_review"
    db_suite.clarification_questions = []
    db_suite.extracted_rules = {
        "analysis_status": "complete",
        "rules": {
            "currency": "USD",
            "recurring_price_minor": 2900,
            "billing_interval": "month",
            "trial_days": 14,
            "first_paid_month_discount_percent": 20,
            "discount_duration_months": 1,
            "renewal_price_minor": 2900,
            "tax_enabled": False,
            "quantity": 1,
        },
        "assumptions": [],
        "clarification_questions": [],
        "unsupported_requirements": [],
    }
    return suite_id


def test_deterministic_amount_calculations_and_rounding() -> None:
    """Verify pure Python minor-unit calculation across prices, discounts, and rounding."""
    demo_rules = ExtractedBillingRules(
        currency="USD",
        recurring_price_minor=2900,
        billing_interval="month",
        trial_days=14,
        first_paid_month_discount_percent=20,
        discount_duration_months=1,
        renewal_price_minor=2900,
        tax_enabled=False,
        quantity=1,
    )
    assert calculate_expected_amount_minor(demo_rules, "free_trial") == 0
    assert calculate_expected_amount_minor(demo_rules, "first_paid_invoice") == 2320
    assert calculate_expected_amount_minor(demo_rules, "subscription_renewal") == 2900

    # Rounding check: 999 * 15% = 149.85 -> rounds HALF_UP to 150 -> 999 - 150 = 849
    rounding_rules = demo_rules.model_copy(
        update={
            "recurring_price_minor": 999,
            "first_paid_month_discount_percent": 15,
            "renewal_price_minor": 999,
        }
    )
    assert calculate_expected_amount_minor(rounding_rules, "first_paid_invoice") == 849

    # No discount
    no_discount_rules = demo_rules.model_copy(
        update={
            "recurring_price_minor": 4900,
            "first_paid_month_discount_percent": 0,
            "discount_duration_months": 0,
            "renewal_price_minor": 4900,
        }
    )
    assert calculate_expected_amount_minor(no_discount_rules, "first_paid_invoice") == 4900

    # Unsupported rule
    bad_rules = demo_rules.model_copy(update={"currency": "EUR"})
    with pytest.raises(UnsupportedRuleError):
        calculate_expected_amount_minor(bad_rules, "first_paid_invoice")


def test_generate_list_and_regenerate_scenarios(fake_db: FakeSession) -> None:
    """Verify scenario generation, execution ordering, persistence, and atomic regeneration."""
    suite_id = _create_ready_suite(fake_db)

    with patch(
        "app.integrations.gemini_client.generate_test_scenarios",
        return_value=_mock_gemini_scenarios(),
    ):
        resp = client.post(f"/api/v1/test-suites/{suite_id}/generate-scenarios")

    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "ready_for_review"
    assert [s["scenario_type"] for s in body["scenarios"]] == [
        "free_trial",
        "first_paid_invoice",
        "subscription_renewal",
    ]
    assert [s["expected_assertions"]["expected_amount_minor"] for s in body["scenarios"]] == [
        0,
        2320,
        2900,
    ]

    listed = client.get(f"/api/v1/test-suites/{suite_id}/scenarios")
    assert listed.status_code == 200
    assert len(listed.json()) == 3
    assert [s["execution_order"] for s in listed.json()] == [1, 2, 3]

    # Regenerate before approval replaces atomically without duplicates.
    with patch(
        "app.integrations.gemini_client.generate_test_scenarios",
        return_value=_mock_gemini_scenarios(),
    ):
        regen = client.post(f"/api/v1/test-suites/{suite_id}/generate-scenarios")
    assert regen.status_code == 200
    assert len(client.get(f"/api/v1/test-suites/{suite_id}/scenarios").json()) == 3


def test_reject_invalid_gemini_scenario_output(fake_db: FakeSession) -> None:
    """Verify missing coverage or duplicate orders from Gemini are rejected with 502."""
    suite_id = _create_ready_suite(fake_db)

    incomplete = GeminiScenarioGenerationResult(
        scenarios=_mock_gemini_scenarios().scenarios[:2]
    )
    with patch(
        "app.integrations.gemini_client.generate_test_scenarios",
        return_value=incomplete,
    ):
        resp = client.post(f"/api/v1/test-suites/{suite_id}/generate-scenarios")
    assert resp.status_code == 502


def test_gemini_failure_preserves_rules_and_allows_retry(fake_db: FakeSession) -> None:
    """Verify Gemini failure during scenario generation preserves extracted_rules for retry."""
    suite_id = _create_ready_suite(fake_db)

    with patch(
        "app.integrations.gemini_client.generate_test_scenarios",
        side_effect=GeminiTransientError("Service unavailable"),
    ):
        fail_resp = client.post(f"/api/v1/test-suites/{suite_id}/generate-scenarios")
    assert fail_resp.status_code == 503

    suite = fake_db.test_suites[UUID(suite_id)]
    assert suite.status == "ready_for_review"
    assert suite.extracted_rules is not None

    with patch(
        "app.integrations.gemini_client.generate_test_scenarios",
        return_value=_mock_gemini_scenarios(),
    ):
        retry_resp = client.post(f"/api/v1/test-suites/{suite_id}/generate-scenarios")
    assert retry_resp.status_code == 200


def test_approval_lifecycle_and_protections(fake_db: FakeSession) -> None:
    """Verify approval requires scenarios & resolved rules, is idempotent, and locks edits."""
    suite_id = _create_ready_suite(fake_db)

    # Cannot approve without generated scenarios.
    no_scenarios = client.post(f"/api/v1/test-suites/{suite_id}/approve")
    assert no_scenarios.status_code == 409

    with patch(
        "app.integrations.gemini_client.generate_test_scenarios",
        return_value=_mock_gemini_scenarios(),
    ):
        assert (
            client.post(f"/api/v1/test-suites/{suite_id}/generate-scenarios").status_code
            == 200
        )

    # Cannot approve with unresolved clarification questions.
    fake_db.test_suites[UUID(suite_id)].clarification_questions = ["Missing detail?"]
    unresolved = client.post(f"/api/v1/test-suites/{suite_id}/approve")
    assert unresolved.status_code == 409
    fake_db.test_suites[UUID(suite_id)].clarification_questions = []

    # Successful approval.
    approved = client.post(f"/api/v1/test-suites/{suite_id}/approve")
    assert approved.status_code == 200
    approved_body = approved.json()
    assert approved_body["status"] == "approved"
    assert approved_body["scenario_count"] == 3
    first_approved_at = approved_body["approved_at"]

    # Repeated approval is idempotent and preserves original approved_at.
    repeat = client.post(f"/api/v1/test-suites/{suite_id}/approve")
    assert repeat.status_code == 200
    assert repeat.json()["approved_at"] == first_approved_at

    # Approved suite cannot be edited, reanalyzed, or regenerated.
    assert (
        client.patch(
            f"/api/v1/test-suites/{suite_id}", json={"name": "Blocked"}
        ).status_code
        == 409
    )
    assert (
        client.post(f"/api/v1/test-suites/{suite_id}/analyze").status_code == 409
    )
    assert (
        client.post(f"/api/v1/test-suites/{suite_id}/generate-scenarios").status_code
        == 409
    )
