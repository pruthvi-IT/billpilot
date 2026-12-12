from datetime import UTC, datetime
import hashlib
import json
import re
import threading
from typing import Any
from uuid import UUID, uuid4

from fastapi import HTTPException, status
from pydantic import ValidationError
from sqlalchemy import select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.core.config import settings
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
from app.models.billing_analysis import BillingAnalysis
from app.models.test_execution import TestExecution
from app.models.test_result import TestResult
from app.models.test_suite import TestSuite
from app.prompts.billing_root_cause_prompt import ROOT_CAUSE_PROMPT_VERSION
from app.schemas.billing_configuration import BillingConfiguration
from app.schemas.root_cause_analysis import (
    BillingAnalysisResponse,
    BillingAnalysisSummaryResponse,
    GeminiRootCauseAnalysisOutput,
    RootCauseFindingResponse,
    SuggestedConfigChange,
)

_analysis_locks_guard = threading.Lock()
_analysis_locks: dict[UUID, threading.Lock] = {}
_INVOICE_ID_PATTERN = re.compile(r"\bin_[A-Za-z0-9_]+\b")


def _get_analysis_lock(execution_id: UUID) -> threading.Lock:
    with _analysis_locks_guard:
        if execution_id not in _analysis_locks:
            _analysis_locks[execution_id] = threading.Lock()
        return _analysis_locks[execution_id]


def _coerce_typed_value(raw_value: str, expected_type: type[Any]) -> bool | int | str:
    cleaned = raw_value.strip()
    if expected_type is bool:
        lowered = cleaned.lower()
        if lowered == "true":
            return True
        if lowered == "false":
            return False
        raise ValueError(f"Invalid boolean value: {raw_value}")
    if expected_type is int:
        if cleaned.lower() in {"true", "false"}:
            raise ValueError(f"Expected integer, got boolean: {raw_value}")
        return int(cleaned)
    return cleaned


def _build_analysis_context(
    execution: TestExecution,
    suite: TestSuite,
    results: list[TestResult],
) -> tuple[dict[str, Any], set[str], set[str], dict[str, Any]]:
    """Construct sanitized Gemini context and collect valid evidence IDs."""
    snapshot = execution.input_snapshot or {}
    proposed_config = dict(snapshot.get("proposed_configuration") or {})
    evidence = snapshot.get("simulation_evidence") or {}

    valid_invoice_ids: set[str] = set()
    sanitized_invoices: dict[str, list[dict[str, Any]]] = {}
    for key in ("initial_invoices", "first_paid_invoices", "renewal_invoices"):
        period_list = []
        for inv in evidence.get(key) or []:
            inv_id = inv.get("invoice_id")
            if inv_id:
                valid_invoice_ids.add(str(inv_id))
            period_list.append(
                {
                    "invoice_id": inv_id,
                    "status": inv.get("status"),
                    "amount_due_minor": inv.get("amount_due_minor"),
                    "amount_paid_minor": inv.get("amount_paid_minor"),
                    "subtotal_minor": inv.get("subtotal_minor"),
                    "total_minor": inv.get("total_minor"),
                    "currency": inv.get("currency"),
                    "billing_reason": inv.get("billing_reason"),
                    "lines": [
                        {
                            "description": line.get("description"),
                            "amount_minor": line.get("amount_minor"),
                            "currency": line.get("currency"),
                            "period_start": line.get("period_start"),
                            "period_end": line.get("period_end"),
                        }
                        for line in (inv.get("lines") or [])
                    ],
                }
            )
        sanitized_invoices[key] = period_list

    valid_result_ids = {str(r.id) for r in results}
    serialized_results = [
        {
            "result_id": str(r.id),
            "scenario_id": str(r.scenario_id),
            "assertion_key": r.assertion_key,
            "expected_amount_minor": r.expected_amount_minor,
            "actual_amount_minor": r.actual_amount_minor,
            "difference_amount_minor": r.difference_amount_minor,
            "currency": r.currency,
            "status": r.status,
            "stripe_invoice_id": r.stripe_invoice_id,
            "explanation": r.explanation,
        }
        for r in results
    ]

    context = {
        "execution_id": str(execution.id),
        "test_suite_name": suite.name,
        "billing_policy": suite.billing_policy,
        "extracted_rules": snapshot.get("extracted_rules"),
        "proposed_configuration": proposed_config,
        "scenarios": snapshot.get("scenarios") or [],
        "deterministic_results": serialized_results,
        "stripe_evidence": {
            "coupon_id": evidence.get("coupon_id"),
            **sanitized_invoices,
        },
    }
    return context, valid_result_ids, valid_invoice_ids, proposed_config


def _compute_fingerprint(context: dict[str, Any]) -> str:
    payload = {
        "model": settings.gemini_model,
        "prompt_version": ROOT_CAUSE_PROMPT_VERSION,
        "context": context,
    }
    encoded = json.dumps(payload, sort_keys=True, separators=(",", ":")).encode("utf-8")
    return hashlib.sha256(encoded).hexdigest()


def _validate_and_enrich_output(
    output: GeminiRootCauseAnalysisOutput,
    *,
    valid_result_ids: set[str],
    valid_invoice_ids: set[str],
    proposed_config: dict[str, Any],
) -> list[dict[str, Any]]:
    """Validate evidence references and suggested config changes against snapshot."""
    enriched_findings: list[dict[str, Any]] = []

    for finding in output.findings:
        if not finding.related_result_ids:
            raise GeminiResponseError("Finding is missing related_result_ids.")
        for rid in finding.related_result_ids:
            if rid not in valid_result_ids:
                raise GeminiResponseError(
                    "Gemini referenced an unknown deterministic result ID."
                )

        if not finding.evidence_references:
            raise GeminiResponseError("Finding is missing evidence_references.")
        for ref in finding.evidence_references:
            for invoice_id in _INVOICE_ID_PATTERN.findall(ref):
                if invoice_id not in valid_invoice_ids:
                    raise GeminiResponseError(
                        "Gemini referenced a fabricated Stripe invoice identifier."
                    )

        candidate_config = dict(proposed_config)
        validated_changes: list[SuggestedConfigChange] = []
        for change in finding.suggested_configuration_changes:
            if change.field not in proposed_config:
                raise GeminiResponseError(
                    f"Suggested configuration field '{change.field}' does not exist."
                )
            actual_current = proposed_config[change.field]
            expected_type = type(actual_current)
            try:
                parsed_current = _coerce_typed_value(change.current_value, expected_type)
                parsed_suggested = _coerce_typed_value(
                    change.suggested_value, expected_type
                )
            except ValueError as exc:
                raise GeminiResponseError(
                    "Suggested configuration change has an invalid value type."
                ) from exc

            if parsed_current != actual_current:
                raise GeminiResponseError(
                    f"Suggested change current_value for '{change.field}' does not match snapshot."
                )

            candidate_config[change.field] = parsed_suggested
            validated_changes.append(
                SuggestedConfigChange(
                    field=change.field,
                    current_value=parsed_current,
                    suggested_value=parsed_suggested,
                    reason=change.reason,
                )
            )

        if validated_changes:
            try:
                BillingConfiguration(**candidate_config)
            except ValidationError as exc:
                raise GeminiResponseError(
                    "Suggested configuration changes produce an invalid BillingConfiguration."
                ) from exc

        enriched = RootCauseFindingResponse(
            finding_id=str(uuid4()),
            related_result_ids=finding.related_result_ids,
            title=finding.title,
            verified_discrepancy=finding.verified_discrepancy,
            inferred_root_cause=finding.inferred_root_cause,
            confidence_level=finding.confidence_level,
            confidence_reason=finding.confidence_reason,
            severity=finding.severity,
            affected_scenario=finding.affected_scenario,
            evidence_references=finding.evidence_references,
            recommended_actions=finding.recommended_actions,
            suggested_configuration_changes=validated_changes,
            verification_steps=finding.verification_steps,
            assumptions=finding.assumptions,
            clarification_questions=finding.clarification_questions,
        )
        enriched_findings.append(enriched.model_dump())

    return enriched_findings


def _to_analysis_response(model: BillingAnalysis) -> BillingAnalysisResponse:
    return BillingAnalysisResponse(
        analysis_id=model.id,
        execution_id=model.execution_id,
        status=model.status,
        analysis_outcome=model.analysis_outcome,
        generated_at=model.created_at,
        completed_at=model.completed_at,
        model_name=model.model_name,
        response_time_ms=model.response_time_ms,
        prompt_version=model.prompt_version,
        findings=[
            RootCauseFindingResponse.model_validate(item) for item in (model.findings or [])
        ],
        assumptions=list(model.assumptions or []),
        clarification_questions=list(model.clarification_questions or []),
        error_message=model.error_message,
    )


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
        detail="AI root cause analysis failed.",
    )


def analyze_execution_root_cause(
    db: Session,
    execution_id: UUID,
) -> BillingAnalysisResponse:
    """Run or reuse AI-powered root cause analysis for a completed execution."""
    lock = _get_analysis_lock(execution_id)
    if not lock.acquire(blocking=False):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Root cause analysis is already in progress for this execution.",
        )

    try:
        execution = db.get(TestExecution, execution_id)
        if execution is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Test execution not found.",
            )

        if execution.status != "completed":
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Root cause analysis is only available for completed executions with verified results.",
            )

        results = list(
            db.scalars(
                select(TestResult)
                .where(TestResult.execution_id == execution_id)
                .order_by(TestResult.created_at.asc())
            ).all()
        )
        if not results:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Deterministic verification results are required before root cause analysis.",
            )

        suite = db.get(TestSuite, execution.test_suite_id)
        if suite is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Associated test suite not found.",
            )

        context, valid_result_ids, valid_invoice_ids, proposed_config = (
            _build_analysis_context(execution, suite, results)
        )
        fingerprint = _compute_fingerprint(context)

        existing = db.scalar(
            select(BillingAnalysis).where(
                BillingAnalysis.execution_id == execution_id,
                BillingAnalysis.input_fingerprint == fingerprint,
            )
        )
        if existing is not None:
            if existing.status == "completed":
                return _to_analysis_response(existing)
            if existing.status == "running":
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail="Root cause analysis is already in progress for this execution.",
                )

        has_failures = any(r.status == "fail" for r in results)
        if not has_failures:
            now = datetime.now(UTC)
            if existing is None:
                analysis = BillingAnalysis(
                    execution_id=execution.id,
                    status="completed",
                    analysis_outcome="no_discrepancies",
                    findings=[],
                    assumptions=[],
                    clarification_questions=[],
                    model_name="deterministic-short-circuit",
                    prompt_version=ROOT_CAUSE_PROMPT_VERSION,
                    input_fingerprint=fingerprint,
                    response_time_ms=0,
                    retry_count=0,
                    completed_at=now,
                )
                db.add(analysis)
            else:
                analysis = existing
                analysis.status = "completed"
                analysis.analysis_outcome = "no_discrepancies"
                analysis.findings = []
                analysis.error_message = None
                analysis.completed_at = now
            try:
                db.commit()
                db.refresh(analysis)
            except SQLAlchemyError as exc:
                db.rollback()
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="Failed to persist root cause analysis.",
                ) from exc
            return _to_analysis_response(analysis)

        if existing is None:
            analysis = BillingAnalysis(
                execution_id=execution.id,
                status="running",
                findings=[],
                assumptions=[],
                clarification_questions=[],
                model_name=settings.gemini_model,
                prompt_version=ROOT_CAUSE_PROMPT_VERSION,
                input_fingerprint=fingerprint,
                retry_count=0,
            )
            db.add(analysis)
        else:
            analysis = existing
            analysis.status = "running"
            analysis.error_message = None

        try:
            db.commit()
            db.refresh(analysis)
        except SQLAlchemyError as exc:
            db.rollback()
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Failed to start root cause analysis.",
            ) from exc

        try:
            raw_output, elapsed_ms, retry_count = gemini_client.generate_root_cause_analysis(
                context
            )
            enriched_findings = _validate_and_enrich_output(
                raw_output,
                valid_result_ids=valid_result_ids,
                valid_invoice_ids=valid_invoice_ids,
                proposed_config=proposed_config,
            )
        except GeminiIntegrationError as exc:
            analysis.status = "failed"
            analysis.error_message = str(exc)
            try:
                db.commit()
            except SQLAlchemyError:
                db.rollback()
            raise _map_gemini_http_error(exc) from exc

        analysis.status = "completed"
        analysis.analysis_outcome = raw_output.analysis_outcome
        analysis.findings = enriched_findings
        analysis.assumptions = raw_output.assumptions
        analysis.clarification_questions = raw_output.clarification_questions
        analysis.response_time_ms = elapsed_ms
        analysis.retry_count = retry_count
        analysis.error_message = None
        analysis.completed_at = datetime.now(UTC)

        try:
            db.commit()
            db.refresh(analysis)
        except SQLAlchemyError as exc:
            db.rollback()
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Failed to persist root cause analysis findings.",
            ) from exc

        return _to_analysis_response(analysis)
    finally:
        lock.release()


def get_analysis(
    db: Session,
    execution_id: UUID,
    analysis_id: UUID,
) -> BillingAnalysisResponse:
    """Retrieve a specific root cause analysis for an execution."""
    analysis = db.get(BillingAnalysis, analysis_id)
    if analysis is None or analysis.execution_id != execution_id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Billing analysis not found.",
        )
    return _to_analysis_response(analysis)


def list_analyses_for_execution(
    db: Session,
    execution_id: UUID,
) -> list[BillingAnalysisSummaryResponse]:
    """List root cause analysis history for an execution."""
    execution = db.get(TestExecution, execution_id)
    if execution is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Test execution not found.",
        )

    rows = list(
        db.scalars(
            select(BillingAnalysis)
            .where(BillingAnalysis.execution_id == execution_id)
            .order_by(BillingAnalysis.created_at.desc())
        ).all()
    )
    return [
        BillingAnalysisSummaryResponse(
            analysis_id=row.id,
            execution_id=row.execution_id,
            status=row.status,
            analysis_outcome=row.analysis_outcome,
            model_name=row.model_name,
            prompt_version=row.prompt_version,
            response_time_ms=row.response_time_ms,
            created_at=row.created_at,
            completed_at=row.completed_at,
        )
        for row in rows
    ]


def get_latest_completed_analysis(
    db: Session,
    execution_id: UUID,
) -> BillingAnalysisResponse | None:
    """Return the latest completed analysis for an execution, if any."""
    rows = list(
        db.scalars(
            select(BillingAnalysis)
            .where(
                BillingAnalysis.execution_id == execution_id,
                BillingAnalysis.status == "completed",
            )
            .order_by(BillingAnalysis.created_at.desc())
            .limit(1)
        ).all()
    )
    if not rows:
        return None
    return _to_analysis_response(rows[0])
