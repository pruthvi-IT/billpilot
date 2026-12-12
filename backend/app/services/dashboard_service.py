from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.billing_invoice import BillingInvoice
from app.models.project import Project
from app.models.test_execution import TestExecution
from app.models.test_result import TestResult
from app.models.test_suite import TestSuite
from app.models.usage_event import UsageEvent
from app.schemas.dashboard import (
    DashboardBillingSummary,
    DashboardSummaryResponse,
    RecentSimulationSummary,
)


def _compute_financial_outcome(
    execution_status: str,
    passed_checks: int,
    failed_checks: int,
    inconclusive_checks: int,
) -> str:
    """Distinguish execution completion from deterministic financial outcome."""
    if execution_status != "completed":
        return "inconclusive"
    if failed_checks > 0:
        return "failed"
    if inconclusive_checks > 0 or passed_checks == 0:
        return "inconclusive"
    return "passed"


def get_dashboard_summary(db: Session, *, recent_limit: int = 10) -> DashboardSummaryResponse:
    """Compute read-only dashboard metrics from persisted database records."""
    total_projects = int(db.scalar(select(func.count()).select_from(Project)) or 0)

    executions = db.execute(
        select(
            TestExecution,
            TestSuite.name.label("suite_name"),
            TestSuite.project_id.label("project_id"),
            Project.name.label("project_name"),
        )
        .join(TestSuite, TestExecution.test_suite_id == TestSuite.id)
        .join(Project, TestSuite.project_id == Project.id)
        .order_by(TestExecution.created_at.desc())
    ).all()

    all_results = db.scalars(select(TestResult)).all()

    results_by_execution: dict[object, list[TestResult]] = {}
    passed_checks = 0
    failed_checks = 0
    inconclusive_assertions = 0

    overbilling_by_key: dict[str, int] = {}
    underbilling_by_key: dict[str, int] = {}

    for result in all_results:
        results_by_execution.setdefault(result.execution_id, []).append(result)
        if result.status == "pass":
            passed_checks += 1
        elif result.status == "fail":
            failed_checks += 1
            diff = result.difference_amount_minor or 0
            dedup_key = (
                f"inv:{result.stripe_invoice_id}:{result.assertion_key}"
                if result.stripe_invoice_id
                else f"res:{result.id}"
            )
            if diff > 0:
                existing = overbilling_by_key.get(dedup_key, 0)
                if diff > existing:
                    overbilling_by_key[dedup_key] = diff
            elif diff < 0:
                abs_diff = abs(diff)
                existing = underbilling_by_key.get(dedup_key, 0)
                if abs_diff > existing:
                    underbilling_by_key[dedup_key] = abs_diff
        else:
            inconclusive_assertions += 1

    completed_test_suites = 0
    inconclusive_executions = 0
    recent_simulations: list[RecentSimulationSummary] = []

    for idx, (execution, suite_name, project_id, project_name) in enumerate(executions):
        exec_results = results_by_execution.get(execution.id, [])
        exec_passed = sum(1 for r in exec_results if r.status == "pass")
        exec_failed = sum(1 for r in exec_results if r.status == "fail")
        exec_inconclusive = sum(
            1 for r in exec_results if r.status not in ("pass", "fail")
        )

        if execution.status == "completed":
            completed_test_suites += 1
        if (
            execution.status != "completed"
            or exec_inconclusive > 0
            or (execution.status == "completed" and not exec_results)
        ):
            inconclusive_executions += 1

        if idx < recent_limit:
            duration_seconds: int | None = None
            if execution.started_at and execution.completed_at:
                duration_seconds = max(
                    0,
                    int((execution.completed_at - execution.started_at).total_seconds()),
                )

            recent_simulations.append(
                RecentSimulationSummary(
                    execution_id=execution.id,
                    test_suite_id=execution.test_suite_id,
                    test_suite_name=suite_name,
                    project_id=project_id,
                    project_name=project_name,
                    execution_status=execution.status,
                    financial_outcome=_compute_financial_outcome(
                        execution.status,
                        exec_passed,
                        exec_failed,
                        exec_inconclusive,
                    ),
                    passed_checks=exec_passed,
                    failed_checks=exec_failed,
                    inconclusive_checks=exec_inconclusive,
                    created_at=execution.created_at,
                    started_at=execution.started_at,
                    completed_at=execution.completed_at,
                    duration_seconds=duration_seconds,
                )
            )

    reported_usage_events = db.scalars(
        select(UsageEvent).where(UsageEvent.status == "reported")
    ).all()
    reported_billable_suites = sum(event.quantity for event in reported_usage_events)
    unit_price_minor = settings.billing_unit_price_minor
    currency = settings.billing_currency.upper()
    estimated_upcoming_charges_minor = sum(
        event.quantity * event.unit_price_minor for event in reported_usage_events
    )

    latest_invoice = db.scalar(
        select(BillingInvoice).order_by(BillingInvoice.created_at.desc()).limit(1)
    )

    billing_summary = DashboardBillingSummary(
        reported_billable_suites=reported_billable_suites,
        unit_price_minor=unit_price_minor,
        currency=currency,
        estimated_upcoming_charges_minor=estimated_upcoming_charges_minor,
        latest_invoice_status=latest_invoice.status if latest_invoice else None,
        latest_invoice_amount_due_minor=(
            latest_invoice.amount_due_minor if latest_invoice else None
        ),
        latest_invoice_amount_paid_minor=(
            latest_invoice.amount_paid_minor if latest_invoice else None
        ),
        latest_invoice_paid_at=latest_invoice.paid_at if latest_invoice else None,
    )

    return DashboardSummaryResponse(
        total_projects=total_projects,
        completed_test_suites=completed_test_suites,
        passed_financial_checks=passed_checks,
        failed_financial_checks=failed_checks,
        inconclusive_assertions=inconclusive_assertions,
        total_evaluated_assertions=(
            passed_checks + failed_checks + inconclusive_assertions
        ),
        inconclusive_executions=inconclusive_executions,
        detected_overbilling_minor=sum(overbilling_by_key.values()),
        detected_underbilling_minor=sum(underbilling_by_key.values()),
        currency=currency,
        recent_simulations=recent_simulations,
        billing=billing_summary,
    )
