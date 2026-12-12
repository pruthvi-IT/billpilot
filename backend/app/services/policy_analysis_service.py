from uuid import UUID

from fastapi import HTTPException, status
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
from app.schemas.billing_policy import (
    BillingPolicyExtractionResult,
    PolicyAnalysisResponse,
)
from app.services.test_suite_service import get_test_suite

ANALYZABLE_STATUSES = {"draft", "needs_clarification", "failed", "ready_for_review"}


def _enforce_scope_and_completeness(
    result: BillingPolicyExtractionResult,
) -> BillingPolicyExtractionResult:
    """Verify extracted rules obey supported scope and completeness invariants."""
    rules = result.rules
    unsupported = list(result.unsupported_requirements)

    if rules.currency is not None and rules.currency != "USD":
        unsupported.append(f"Unsupported currency: {rules.currency}. Only USD is supported.")
    if rules.tax_enabled is True:
        unsupported.append("Taxes are not supported yet (tax_enabled must be false).")
    if rules.quantity is not None and rules.quantity != 1:
        unsupported.append(
            f"Unsupported quantity: {rules.quantity}. Only quantity=1 is supported."
        )
    if rules.discount_duration_months is not None and rules.discount_duration_months > 1:
        unsupported.append(
            "Only single-month first-paid-period discounts (0 or 1 month) are supported."
        )

    if unsupported:
        return result.model_copy(
            update={
                "analysis_status": "unsupported",
                "unsupported_requirements": list(dict.fromkeys(unsupported)),
            }
        )

    if result.analysis_status == "complete":
        missing: list[str] = []
        if rules.currency is None:
            missing.append("What currency applies to the subscription?")
        if rules.recurring_price_minor is None:
            missing.append("What is the recurring subscription price?")
        if rules.billing_interval is None:
            missing.append("What is the billing interval?")
        if rules.renewal_price_minor is None:
            missing.append("What is the renewal price after the initial period?")
        if rules.tax_enabled is None:
            missing.append("Do taxes apply to this subscription?")
        if rules.quantity is None:
            missing.append("How many units (quantity) are included per subscription?")

        if missing:
            questions = list(dict.fromkeys([*result.clarification_questions, *missing]))
            return result.model_copy(
                update={
                    "analysis_status": "needs_clarification",
                    "clarification_questions": questions,
                }
            )

    return result


def analyze_test_suite(db: Session, suite_id: UUID) -> PolicyAnalysisResponse:
    """Analyze a test suite's natural-language billing policy using Gemini."""
    suite = get_test_suite(db, suite_id)

    if suite.status == "analyzing":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Test suite analysis is already in progress.",
        )
    if suite.status == "approved":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Approved test suites cannot be reanalyzed.",
        )
    if suite.status not in ANALYZABLE_STATUSES:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Test suite cannot be analyzed in its current status.",
        )

    billing_policy = suite.billing_policy
    suite.status = "analyzing"
    try:
        db.commit()
        db.refresh(suite)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to start test suite analysis.",
        ) from exc

    try:
        raw_result = gemini_client.extract_billing_policy(billing_policy)
        analysis = _enforce_scope_and_completeness(raw_result)
    except GeminiIntegrationError as exc:
        suite.status = "failed"
        try:
            db.commit()
        except SQLAlchemyError:
            db.rollback()

        if isinstance(exc, (GeminiConfigError, GeminiAuthError, GeminiTransientError)):
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=str(exc),
            ) from exc
        if isinstance(exc, GeminiRateLimitError):
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail=str(exc),
            ) from exc
        if isinstance(exc, (GeminiModelError, GeminiResponseError)):
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=str(exc),
            ) from exc
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="AI policy analysis failed.",
        ) from exc

    if analysis.analysis_status == "complete":
        next_status = "ready_for_review"
    else:
        next_status = "needs_clarification"

    suite.extracted_rules = analysis.model_dump()
    suite.clarification_questions = analysis.clarification_questions
    suite.status = next_status

    try:
        db.commit()
        db.refresh(suite)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to persist policy analysis results.",
        ) from exc

    return PolicyAnalysisResponse(
        test_suite_id=suite.id,
        test_suite_status=suite.status,
        analysis=analysis,
    )
