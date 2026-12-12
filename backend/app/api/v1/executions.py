from uuid import UUID

from fastapi import APIRouter, Depends, Header, Query, status
from sqlalchemy.orm import Session

from app.api.dependencies import (
    execution_quota_guard,
    get_current_user,
    rate_limit_ai,
)
from app.db.session import get_db
from app.schemas.execution import TestExecutionListResponse, TestExecutionResponse
from app.schemas.report import ExecutionFinancialReportResponse
from app.schemas.root_cause_analysis import (
    BillingAnalysisResponse,
    BillingAnalysisSummaryResponse,
)
from app.services import (
    execution_service,
    financial_verification_service,
    root_cause_analysis_service,
)

router = APIRouter(
    tags=["Executions"],
    dependencies=[Depends(get_current_user)],
)


@router.post(
    "/test-suites/{suite_id}/executions",
    response_model=TestExecutionResponse,
    status_code=status.HTTP_202_ACCEPTED,
    dependencies=[Depends(execution_quota_guard)],
)
def execute_test_suite(
    suite_id: UUID,
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key"),
    db: Session = Depends(get_db),
) -> TestExecutionResponse:
    """Enqueue an approved test suite execution for durable background processing."""
    execution = execution_service.execute_test_suite(
        db,
        suite_id,
        idempotency_key=idempotency_key,
    )
    return TestExecutionResponse.model_validate(execution)


@router.get(
    "/executions/{execution_id}",
    response_model=TestExecutionResponse,
    status_code=status.HTTP_200_OK,
)
def get_execution(
    execution_id: UUID,
    db: Session = Depends(get_db),
) -> TestExecutionResponse:
    """Retrieve a test execution and its collected simulation evidence."""
    execution = execution_service.get_execution(db, execution_id)
    return TestExecutionResponse.model_validate(execution)


@router.get(
    "/test-suites/{suite_id}/executions",
    response_model=TestExecutionListResponse,
    status_code=status.HTTP_200_OK,
)
def list_test_suite_executions(
    suite_id: UUID,
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
) -> TestExecutionListResponse:
    """List test executions for a test suite with pagination."""
    items, total = execution_service.list_executions_for_suite(
        db,
        suite_id=suite_id,
        limit=limit,
        offset=offset,
    )
    return TestExecutionListResponse(
        items=[TestExecutionResponse.model_validate(item) for item in items],
        total=total,
        limit=limit,
        offset=offset,
    )


@router.post(
    "/executions/{execution_id}/verify",
    response_model=ExecutionFinancialReportResponse,
    status_code=status.HTTP_200_OK,
)
def verify_execution(
    execution_id: UUID,
    db: Session = Depends(get_db),
) -> ExecutionFinancialReportResponse:
    """Run deterministic financial verification for an execution (idempotent)."""
    return financial_verification_service.verify_execution(db, execution_id)


@router.get(
    "/executions/{execution_id}/report",
    response_model=ExecutionFinancialReportResponse,
    status_code=status.HTTP_200_OK,
)
def get_execution_report(
    execution_id: UUID,
    db: Session = Depends(get_db),
) -> ExecutionFinancialReportResponse:
    """Retrieve the deterministic financial verification report for an execution."""
    return financial_verification_service.get_execution_report(db, execution_id)


@router.post(
    "/executions/{execution_id}/analyses",
    response_model=BillingAnalysisResponse,
    status_code=status.HTTP_200_OK,
    dependencies=[Depends(rate_limit_ai)],
)
def analyze_execution_root_cause(
    execution_id: UUID,
    db: Session = Depends(get_db),
) -> BillingAnalysisResponse:
    """Generate or reuse AI-powered root cause analysis for a completed execution."""
    return root_cause_analysis_service.analyze_execution_root_cause(db, execution_id)


@router.get(
    "/executions/{execution_id}/analyses",
    response_model=list[BillingAnalysisSummaryResponse],
    status_code=status.HTTP_200_OK,
)
def list_execution_analyses(
    execution_id: UUID,
    db: Session = Depends(get_db),
) -> list[BillingAnalysisSummaryResponse]:
    """List root cause analysis history for an execution."""
    return root_cause_analysis_service.list_analyses_for_execution(db, execution_id)


@router.get(
    "/executions/{execution_id}/analyses/{analysis_id}",
    response_model=BillingAnalysisResponse,
    status_code=status.HTTP_200_OK,
)
def get_execution_analysis(
    execution_id: UUID,
    analysis_id: UUID,
    db: Session = Depends(get_db),
) -> BillingAnalysisResponse:
    """Retrieve a specific root cause analysis with findings and recommendations."""
    return root_cause_analysis_service.get_analysis(db, execution_id, analysis_id)
