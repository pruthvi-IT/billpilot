from datetime import UTC, datetime
import threading
from typing import Any
from uuid import UUID

from fastapi import HTTPException, status
from pydantic import ValidationError
from sqlalchemy import delete, select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.integrations import gemini_client
from app.integrations.gemini_client import (
    GeminiAuthError,
    GeminiConfigError,
    GeminiIntegrationError,
    GeminiModelError,
    GeminiRateLimitError,
    GeminiResponseError,
    GeminiTransientError,
)
from app.models.test_scenario import TestScenario
from app.models.test_suite import TestSuite
from app.schemas.billing_policy import ExtractedBillingRules
from app.schemas.test_scenario import (
    ExpectedAssertions,
    GeminiGeneratedScenario,
    REQUIRED_SCENARIO_TYPES,
    ScenarioGenerationResponse,
    TestScenarioResponse,
    TestSuiteApprovalResponse,
)
from app.services.assertion_builder import (
    UnsupportedRuleError,
    build_expected_assertions,
    validate_rules_for_scenario_generation,
)
from app.services.test_suite_service import get_test_suite

_locks_guard = threading.Lock()
_generation_locks: dict[UUID, threading.Lock] = {}


def _get_generation_lock(suite_id: UUID) -> threading.Lock:
    with _locks_guard:
        if suite_id not in _generation_locks:
            _generation_locks[suite_id] = threading.Lock()
        return _generation_locks[suite_id]


def _validate_extracted_rules_for_suite(suite: TestSuite) -> ExtractedBillingRules:
    if suite.clarification_questions:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Unresolved clarification questions must be resolved before proceeding.",
        )
    if not suite.extracted_rules or not isinstance(suite.extracted_rules, dict):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Billing policy must be analyzed before generating scenarios or approving.",
        )

    analysis_status = suite.extracted_rules.get("analysis_status")
    unsupported = suite.extracted_rules.get("unsupported_requirements") or []
    if analysis_status != "complete" or unsupported:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Billing policy analysis is incomplete or contains unsupported requirements.",
        )

    raw_rules = suite.extracted_rules.get("rules")
    if not isinstance(raw_rules, dict):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Extracted billing rules are missing.",
        )

    try:
        rules = ExtractedBillingRules.model_validate(raw_rules)
        validate_rules_for_scenario_generation(rules)
    except (ValidationError, UnsupportedRuleError) as exc:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Extracted billing rules are invalid or unsupported: {exc}",
        ) from exc

    return rules


def _validate_generated_scenarios(
    scenarios: list[GeminiGeneratedScenario],
) -> list[GeminiGeneratedScenario]:
    if len(scenarios) != len(REQUIRED_SCENARIO_TYPES):
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Gemini did not generate the required three lifecycle scenarios.",
        )

    seen_types = [s.scenario_type for s in scenarios]
    if set(seen_types) != set(REQUIRED_SCENARIO_TYPES):
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Generated scenarios must cover free_trial, first_paid_invoice, and subscription_renewal.",
        )

    orders = [s.execution_order for s in scenarios]
    if len(set(orders)) != len(orders):
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Generated scenarios must have unique execution orders.",
        )

    return sorted(scenarios, key=lambda item: item.execution_order)


def _map_gemini_http_error(exc: GeminiIntegrationError) -> HTTPException:
    if isinstance(exc, (GeminiConfigError, GeminiAuthError, GeminiTransientError)):
        return HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        )
    if isinstance(exc, GeminiRateLimitError):
        return HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=str(exc),
        )
    if isinstance(exc, (GeminiModelError, GeminiResponseError)):
        return HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=str(exc),
        )
    return HTTPException(
        status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
        detail="AI scenario generation failed.",
    )


def generate_scenarios_for_suite(
    db: Session,
    suite_id: UUID,
) -> ScenarioGenerationResponse:
    """Generate and atomically persist lifecycle test scenarios for a suite."""
    suite = get_test_suite(db, suite_id)

    if suite.status == "approved":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Approved test suites cannot be modified.",
        )
    if suite.status != "ready_for_review":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Test suite must be in ready_for_review status to generate scenarios.",
        )

    rules = _validate_extracted_rules_for_suite(suite)
    rules_payload: dict[str, Any] = rules.model_dump()

    # Release any read transaction before waiting on the external Gemini API.
    db.rollback()

    lock = _get_generation_lock(suite_id)
    if not lock.acquire(blocking=False):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Scenario generation is already in progress for this test suite.",
        )

    try:
        try:
            generated = gemini_client.generate_test_scenarios(rules_payload)
        except GeminiIntegrationError as exc:
            raise _map_gemini_http_error(exc) from exc

        ordered_scenarios = _validate_generated_scenarios(generated.scenarios)

        new_models: list[TestScenario] = []
        for scenario in ordered_scenarios:
            assertions = build_expected_assertions(rules, scenario)
            new_models.append(
                TestScenario(
                    test_suite_id=suite_id,
                    name=scenario.name.strip(),
                    description=scenario.description.strip(),
                    scenario_type=scenario.scenario_type,
                    execution_order=scenario.execution_order,
                    parameters=scenario.parameters.model_dump(),
                    expected_assertions=assertions.model_dump(),
                )
            )

        try:
            db.execute(
                delete(TestScenario).where(TestScenario.test_suite_id == suite_id)
            )
            for model in new_models:
                db.add(model)
            db.commit()
            for model in new_models:
                db.refresh(model)
        except SQLAlchemyError as exc:
            db.rollback()
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Failed to persist generated test scenarios.",
            ) from exc

        return ScenarioGenerationResponse(
            test_suite_id=suite_id,
            status=suite.status,
            scenarios=[TestScenarioResponse.model_validate(m) for m in new_models],
        )
    finally:
        lock.release()


def list_scenarios_for_suite(db: Session, suite_id: UUID) -> list[TestScenario]:
    """Retrieve all persisted scenarios for a test suite in execution order."""
    get_test_suite(db, suite_id)
    return list(
        db.scalars(
            select(TestScenario)
            .where(TestScenario.test_suite_id == suite_id)
            .order_by(TestScenario.execution_order.asc())
        ).all()
    )


def approve_test_suite(db: Session, suite_id: UUID) -> TestSuiteApprovalResponse:
    """Validate rules and scenarios, then approve the test suite."""
    suite = get_test_suite(db, suite_id)
    scenarios = list_scenarios_for_suite(db, suite_id)

    if suite.status == "approved":
        assert suite.approved_at is not None
        return TestSuiteApprovalResponse(
            id=suite.id,
            status=suite.status,
            approved_at=suite.approved_at,
            scenario_count=len(scenarios),
        )

    if suite.status != "ready_for_review":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Test suite must be in ready_for_review status before approval.",
        )

    _validate_extracted_rules_for_suite(suite)

    scenario_types = {s.scenario_type for s in scenarios}
    if not set(REQUIRED_SCENARIO_TYPES).issubset(scenario_types):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="All required lifecycle scenarios must be generated before approval.",
        )

    for scenario in scenarios:
        try:
            ExpectedAssertions.model_validate(scenario.expected_assertions)
        except ValidationError as exc:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Scenario expected assertions are invalid.",
            ) from exc

    suite.status = "approved"
    suite.approved_at = datetime.now(UTC)

    try:
        db.commit()
        db.refresh(suite)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to approve test suite.",
        ) from exc

    assert suite.approved_at is not None
    return TestSuiteApprovalResponse(
        id=suite.id,
        status=suite.status,
        approved_at=suite.approved_at,
        scenario_count=len(scenarios),
    )
