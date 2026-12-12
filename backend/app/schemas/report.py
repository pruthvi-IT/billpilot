from datetime import datetime
from typing import Any
from uuid import UUID

from pydantic import BaseModel

from app.schemas.root_cause_analysis import BillingAnalysisResponse
from app.schemas.verification import VerificationResultResponse


class ExecutionFinancialReportResponse(BaseModel):
    """Financial verification report returned by GET /api/v1/executions/{execution_id}/report."""

    execution_id: UUID
    test_suite_name: str
    execution_status: str
    financial_outcome: str
    total_assertions: int
    passed_assertions: int
    failed_assertions: int
    error_assertions: int
    skipped_assertions: int
    currency: str
    total_overbilling_minor: int
    total_underbilling_minor: int
    results: list[VerificationResultResponse]
    stripe_evidence: dict[str, Any] | None = None
    verified_at: datetime | None = None
    analysis_available: bool = False
    latest_analysis: BillingAnalysisResponse | None = None
