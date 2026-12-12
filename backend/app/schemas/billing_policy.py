from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field, StrictInt, field_validator


class ExtractedBillingRules(BaseModel):
    """Structured billing rules extracted from a natural-language policy."""

    currency: str | None = None
    recurring_price_minor: StrictInt | None = Field(default=None, ge=1)
    billing_interval: Literal["month"] | None = None
    trial_days: StrictInt | None = Field(default=None, ge=0, le=365)
    first_paid_month_discount_percent: StrictInt | None = Field(
        default=None, ge=0, le=100
    )
    discount_duration_months: StrictInt | None = Field(default=None, ge=0)
    renewal_price_minor: StrictInt | None = Field(default=None, ge=1)
    tax_enabled: bool | None = None
    quantity: StrictInt | None = Field(default=None, ge=1)

    @field_validator("currency", mode="before")
    @classmethod
    def normalize_currency(cls, value: object) -> object:
        if isinstance(value, str):
            cleaned = value.strip().upper()
            return cleaned or None
        return value

    @field_validator("billing_interval", mode="before")
    @classmethod
    def normalize_billing_interval(cls, value: object) -> object:
        if isinstance(value, str):
            cleaned = value.strip().lower()
            if cleaned in {"month", "monthly", "per month", "every month", "1 month"}:
                return "month"
            return cleaned or None
        return value


class BillingPolicyExtractionResult(BaseModel):
    """Structured output returned by Gemini for billing policy analysis."""

    analysis_status: Literal["complete", "needs_clarification", "unsupported"]
    rules: ExtractedBillingRules
    assumptions: list[str] = Field(default_factory=list)
    clarification_questions: list[str] = Field(default_factory=list)
    unsupported_requirements: list[str] = Field(default_factory=list)


class PolicyAnalysisResponse(BaseModel):
    """API response returned by POST /api/v1/test-suites/{suite_id}/analyze."""

    test_suite_id: UUID
    test_suite_status: str
    analysis: BillingPolicyExtractionResult
