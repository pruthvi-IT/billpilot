from datetime import datetime
from uuid import UUID

from pydantic import BaseModel


class RecentSimulationSummary(BaseModel):
    """Summary of a recent test suite execution for the dashboard."""

    execution_id: UUID
    test_suite_id: UUID
    test_suite_name: str
    project_id: UUID
    project_name: str
    execution_status: str
    financial_outcome: str
    passed_checks: int
    failed_checks: int
    inconclusive_checks: int
    created_at: datetime
    started_at: datetime | None = None
    completed_at: datetime | None = None
    duration_seconds: int | None = None


class DashboardBillingSummary(BaseModel):
    """BillPilot usage and payment overview for the dashboard."""

    reported_billable_suites: int
    unit_price_minor: int
    currency: str
    estimated_upcoming_charges_minor: int
    latest_invoice_status: str | None = None
    latest_invoice_amount_due_minor: int | None = None
    latest_invoice_amount_paid_minor: int | None = None
    latest_invoice_paid_at: datetime | None = None


class DashboardSummaryResponse(BaseModel):
    """Read-only aggregate metrics for the BillPilot overview dashboard."""

    total_projects: int
    completed_test_suites: int
    passed_financial_checks: int
    failed_financial_checks: int
    inconclusive_assertions: int
    total_evaluated_assertions: int
    inconclusive_executions: int
    detected_overbilling_minor: int
    detected_underbilling_minor: int
    currency: str
    recent_simulations: list[RecentSimulationSummary]
    billing: DashboardBillingSummary
