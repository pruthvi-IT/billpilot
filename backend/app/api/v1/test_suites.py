from uuid import UUID

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy.orm import Session

from app.api.dependencies import get_current_user, rate_limit_ai
from app.db.session import get_db
from app.schemas.billing_policy import PolicyAnalysisResponse
from app.schemas.test_scenario import (
    ScenarioGenerationResponse,
    TestScenarioResponse,
    TestSuiteApprovalResponse,
)
from app.schemas.test_suite import (
    TestSuiteCreate,
    TestSuiteListResponse,
    TestSuiteResponse,
    TestSuiteUpdate,
)
from app.services import policy_analysis_service, scenario_service, test_suite_service

router = APIRouter(
    tags=["Test Suites"],
    dependencies=[Depends(get_current_user)],
)


@router.post(
    "/projects/{project_id}/test-suites",
    response_model=TestSuiteResponse,
    status_code=status.HTTP_201_CREATED,
)
def create_test_suite(
    project_id: UUID,
    payload: TestSuiteCreate,
    db: Session = Depends(get_db),
) -> TestSuiteResponse:
    """Create a new draft test suite under a project."""
    suite = test_suite_service.create_test_suite(db, project_id, payload)
    return TestSuiteResponse.model_validate(suite)


@router.get(
    "/projects/{project_id}/test-suites",
    response_model=TestSuiteListResponse,
    status_code=status.HTTP_200_OK,
)
def list_test_suites(
    project_id: UUID,
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
) -> TestSuiteListResponse:
    """List test suites belonging to a project with pagination."""
    items, total = test_suite_service.list_test_suites(
        db,
        project_id=project_id,
        limit=limit,
        offset=offset,
    )
    return TestSuiteListResponse(
        items=[TestSuiteResponse.model_validate(item) for item in items],
        total=total,
        limit=limit,
        offset=offset,
    )


@router.get(
    "/test-suites/{suite_id}",
    response_model=TestSuiteResponse,
    status_code=status.HTTP_200_OK,
)
def get_test_suite(
    suite_id: UUID,
    db: Session = Depends(get_db),
) -> TestSuiteResponse:
    """Retrieve a test suite by ID."""
    suite = test_suite_service.get_test_suite(db, suite_id)
    return TestSuiteResponse.model_validate(suite)


@router.patch(
    "/test-suites/{suite_id}",
    response_model=TestSuiteResponse,
    status_code=status.HTTP_200_OK,
)
def update_test_suite(
    suite_id: UUID,
    payload: TestSuiteUpdate,
    db: Session = Depends(get_db),
) -> TestSuiteResponse:
    """Update a test suite while it is in an editable status."""
    suite = test_suite_service.update_test_suite(db, suite_id, payload)
    return TestSuiteResponse.model_validate(suite)


@router.post(
    "/test-suites/{suite_id}/analyze",
    response_model=PolicyAnalysisResponse,
    status_code=status.HTTP_200_OK,
    dependencies=[Depends(rate_limit_ai)],
)
def analyze_test_suite(
    suite_id: UUID,
    db: Session = Depends(get_db),
) -> PolicyAnalysisResponse:
    """Extract structured billing rules from the suite's billing policy using Gemini."""
    return policy_analysis_service.analyze_test_suite(db, suite_id)


@router.post(
    "/test-suites/{suite_id}/generate-scenarios",
    response_model=ScenarioGenerationResponse,
    status_code=status.HTTP_200_OK,
    dependencies=[Depends(rate_limit_ai)],
)
def generate_test_scenarios(
    suite_id: UUID,
    db: Session = Depends(get_db),
) -> ScenarioGenerationResponse:
    """Generate and persist deterministic lifecycle test scenarios for a suite."""
    return scenario_service.generate_scenarios_for_suite(db, suite_id)


@router.get(
    "/test-suites/{suite_id}/scenarios",
    response_model=list[TestScenarioResponse],
    status_code=status.HTTP_200_OK,
)
def list_test_scenarios(
    suite_id: UUID,
    db: Session = Depends(get_db),
) -> list[TestScenarioResponse]:
    """Retrieve persisted test scenarios for a suite in execution order."""
    scenarios = scenario_service.list_scenarios_for_suite(db, suite_id)
    return [TestScenarioResponse.model_validate(item) for item in scenarios]


@router.post(
    "/test-suites/{suite_id}/approve",
    response_model=TestSuiteApprovalResponse,
    status_code=status.HTTP_200_OK,
)
def approve_test_suite(
    suite_id: UUID,
    db: Session = Depends(get_db),
) -> TestSuiteApprovalResponse:
    """Approve a validated test suite with complete lifecycle scenarios."""
    return scenario_service.approve_test_suite(db, suite_id)
