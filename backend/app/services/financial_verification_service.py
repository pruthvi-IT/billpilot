from datetime import UTC, datetime
import threading
from typing import Any
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.models.test_execution import TestExecution
from app.models.test_result import TestResult
from app.models.test_suite import TestSuite
from app.schemas.report import ExecutionFinancialReportResponse
from app.schemas.verification import VerificationResultResponse
from app.services.financial_assertion_engine import (
    AssertionEvaluation,
    ExpectedAssertionInput,
    InvoiceEvidenceInput,
    evaluate_assertion,
    summarize_evaluations,
)

_verify_locks_guard = threading.Lock()
_verification_locks: dict[UUID, threading.Lock] = {}


def _get_verification_lock(execution_id: UUID) -> threading.Lock:
    with _verify_locks_guard:
        if execution_id not in _verification_locks:
            _verification_locks[execution_id] = threading.Lock()
        return _verification_locks[execution_id]


def _to_invoice_inputs(raw_invoices: list[dict[str, Any]]) -> list[InvoiceEvidenceInput]:
    inputs: list[InvoiceEvidenceInput] = []
    for inv in raw_invoices:
        inputs.append(
            InvoiceEvidenceInput(
                invoice_id=inv.get("invoice_id"),
                status=inv.get("status"),
                total_minor=inv.get("total_minor"),
                amount_due_minor=inv.get("amount_due_minor"),
                amount_paid_minor=inv.get("amount_paid_minor"),
                currency=inv.get("currency"),
                livemode=bool(inv.get("livemode", False)),
                customer_id=inv.get("customer_id"),
                subscription_id=inv.get("subscription_id"),
                billing_reason=inv.get("billing_reason"),
            )
        )
    return inputs


def _build_report_from_results(
    execution: TestExecution,
    suite_name: str,
    results: list[TestResult],
) -> ExecutionFinancialReportResponse:
    passed = sum(1 for r in results if r.status == "pass")
    failed = sum(1 for r in results if r.status == "fail")
    errors = sum(1 for r in results if r.status == "error")
    skipped = sum(1 for r in results if r.status == "skipped")

    seen_overbilling: set[str] = set()
    seen_underbilling: set[str] = set()
    total_overbilling = 0
    total_underbilling = 0

    for r in results:
        if r.status != "fail" or r.difference_amount_minor is None:
            continue
        inv_key = r.stripe_invoice_id or f"{r.scenario_id}:{r.assertion_key}"
        if r.difference_amount_minor > 0 and inv_key not in seen_overbilling:
            seen_overbilling.add(inv_key)
            total_overbilling += r.difference_amount_minor
        elif r.difference_amount_minor < 0 and inv_key not in seen_underbilling:
            seen_underbilling.add(inv_key)
            total_underbilling += abs(r.difference_amount_minor)

    if not results:
        outcome = (
            "pending"
            if execution.status in {"pending", "queued", "running"}
            else "inconclusive"
        )
    elif errors > 0 or skipped > 0:
        outcome = "inconclusive"
    elif failed > 0:
        outcome = "failed"
    else:
        outcome = "passed"

    currency = results[0].currency if results else "USD"
    verified_at = execution.completed_at or (
        max((r.created_at for r in results), default=None)
    )
    stripe_evidence = (execution.input_snapshot or {}).get("simulation_evidence")

    return ExecutionFinancialReportResponse(
        execution_id=execution.id,
        test_suite_name=suite_name,
        execution_status=execution.status,
        financial_outcome=outcome,
        total_assertions=len(results),
        passed_assertions=passed,
        failed_assertions=failed,
        error_assertions=errors,
        skipped_assertions=skipped,
        currency=currency,
        total_overbilling_minor=total_overbilling,
        total_underbilling_minor=total_underbilling,
        results=[VerificationResultResponse.model_validate(r) for r in results],
        stripe_evidence=stripe_evidence,
        verified_at=verified_at,
    )


def _list_execution_results(db: Session, execution_id: UUID) -> list[TestResult]:
    return list(
        db.scalars(
            select(TestResult)
            .where(TestResult.execution_id == execution_id)
            .order_by(TestResult.created_at.asc())
        ).all()
    )


def verify_execution(
    db: Session,
    execution_id: UUID,
) -> ExecutionFinancialReportResponse:
    """Deterministically verify Stripe evidence against approved expected assertions."""
    lock = _get_verification_lock(execution_id)
    if not lock.acquire(blocking=False):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Verification is already in progress for this execution.",
        )

    try:
        execution = db.get(TestExecution, execution_id)
        if execution is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Test execution not found.",
            )

        suite = db.get(TestSuite, execution.test_suite_id)
        suite_name = suite.name if suite is not None else "Unknown Test Suite"

        existing_results = _list_execution_results(db, execution_id)
        if execution.status == "completed" or existing_results:
            return _build_report_from_results(execution, suite_name, existing_results)

        snapshot = execution.input_snapshot or {}
        scenarios = snapshot.get("scenarios") or []
        evidence = snapshot.get("simulation_evidence")

        if not scenarios:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Execution snapshot contains no scenarios to verify.",
            )
        if not isinstance(evidence, dict):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Execution has no collected Stripe simulation evidence to verify.",
            )

        expected_customer_id = str(
            evidence.get("customer_id") or execution.stripe_customer_id or ""
        )
        expected_subscription_id = str(
            evidence.get("subscription_id") or execution.stripe_subscription_id or ""
        )
        simulation_livemode = bool(evidence.get("livemode", False))

        period_map: dict[str, list[InvoiceEvidenceInput]] = {
            "free_trial": _to_invoice_inputs(evidence.get("initial_invoices") or []),
            "first_paid_invoice": _to_invoice_inputs(
                evidence.get("first_paid_invoices") or []
            ),
            "subscription_renewal": _to_invoice_inputs(
                evidence.get("renewal_invoices") or []
            ),
        }

        evaluations: list[AssertionEvaluation] = []
        for raw_scenario in scenarios:
            assertions = raw_scenario.get("expected_assertions") or {}
            scenario_type = str(raw_scenario.get("scenario_type") or "")
            expected_input = ExpectedAssertionInput(
                scenario_id=str(raw_scenario["id"]),
                scenario_type=scenario_type,
                scenario_name=str(raw_scenario.get("name") or scenario_type),
                assertion_key=str(
                    assertions.get("assertion_key") or f"{scenario_type}_invoice_amount"
                ),
                expected_amount_minor=assertions.get("expected_amount_minor"),
                currency=str(assertions.get("currency") or "USD"),
            )
            evaluations.append(
                evaluate_assertion(
                    expected_input,
                    period_map.get(scenario_type, []),
                    expected_customer_id=expected_customer_id,
                    expected_subscription_id=expected_subscription_id,
                    simulation_livemode=simulation_livemode,
                )
            )

        final_status, _, _, _ = summarize_evaluations(evaluations)
        now = datetime.now(UTC)

        persisted_results: list[TestResult] = []
        for item in evaluations:
            result_model = TestResult(
                execution_id=execution.id,
                scenario_id=UUID(item.scenario_id),
                assertion_key=item.assertion_key,
                expected_amount_minor=item.expected_amount_minor,
                actual_amount_minor=item.actual_amount_minor,
                difference_amount_minor=item.difference_amount_minor,
                currency=item.currency,
                status=item.status,
                stripe_invoice_id=item.stripe_invoice_id,
                evidence=item.supporting_evidence,
                explanation=item.explanation,
                recommendation=None,
            )
            db.add(result_model)
            persisted_results.append(result_model)

        execution.status = final_status
        if final_status == "completed":
            execution.completed_at = now
        else:
            execution.error_message = (
                "Financial verification was inconclusive due to missing or invalid evidence."
            )

        try:
            db.commit()
            for r in persisted_results:
                db.refresh(r)
            db.refresh(execution)
        except SQLAlchemyError as exc:
            db.rollback()
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Failed to persist financial verification results.",
            ) from exc

        return _build_report_from_results(execution, suite_name, persisted_results)
    finally:
        lock.release()


def get_execution_report(
    db: Session,
    execution_id: UUID,
) -> ExecutionFinancialReportResponse:
    """Retrieve the deterministic financial report for a test execution."""
    execution = db.get(TestExecution, execution_id)
    if execution is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Test execution not found.",
        )

    suite = db.get(TestSuite, execution.test_suite_id)
    suite_name = suite.name if suite is not None else "Unknown Test Suite"
    results = _list_execution_results(db, execution_id)
    report = _build_report_from_results(execution, suite_name, results)

    from app.services.root_cause_analysis_service import get_latest_completed_analysis

    latest_analysis = get_latest_completed_analysis(db, execution_id)
    if latest_analysis is not None:
        report = report.model_copy(
            update={
                "analysis_available": True,
                "latest_analysis": latest_analysis,
            }
        )
    return report
