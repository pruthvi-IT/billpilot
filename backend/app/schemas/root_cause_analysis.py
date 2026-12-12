from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field

ConfidenceLevel = Literal["high", "medium", "low"]
SeverityLevel = Literal["high", "medium", "low"]
AnalysisOutcome = Literal[
    "complete", "needs_more_info", "unsupported", "no_discrepancies"
]
BillingConfigField = Literal[
    "currency",
    "recurring_price_minor",
    "billing_interval",
    "trial_days",
    "discount_enabled",
    "discount_percent",
    "discount_duration_months",
    "tax_enabled",
    "quantity",
]


class GeminiSuggestedConfigChange(BaseModel):
    """Advisory configuration change emitted by Gemini (string-encoded values)."""

    field: BillingConfigField
    current_value: str
    suggested_value: str
    reason: str = Field(min_length=1)


class GeminiRootCauseFinding(BaseModel):
    """Structured finding returned by Gemini for a verified discrepancy."""

    related_result_ids: list[str]
    title: str = Field(min_length=1)
    verified_discrepancy: str = Field(min_length=1)
    inferred_root_cause: str = Field(min_length=1)
    confidence_level: ConfidenceLevel
    confidence_reason: str = Field(min_length=1)
    severity: SeverityLevel
    affected_scenario: str = Field(min_length=1)
    evidence_references: list[str]
    recommended_actions: list[str]
    suggested_configuration_changes: list[GeminiSuggestedConfigChange]
    verification_steps: list[str]
    assumptions: list[str]
    clarification_questions: list[str]


class GeminiRootCauseAnalysisOutput(BaseModel):
    """Structured root cause analysis output returned by Gemini."""

    analysis_outcome: Literal["complete", "needs_more_info", "unsupported"]
    findings: list[GeminiRootCauseFinding]
    assumptions: list[str]
    clarification_questions: list[str]


class SuggestedConfigChange(BaseModel):
    """Validated advisory configuration change with typed values."""

    field: BillingConfigField
    current_value: bool | int | str
    suggested_value: bool | int | str
    reason: str


class RootCauseFindingResponse(BaseModel):
    """Validated root cause finding enriched with backend finding_id."""

    finding_id: str
    related_result_ids: list[str]
    title: str
    verified_discrepancy: str
    inferred_root_cause: str
    confidence_level: ConfidenceLevel
    confidence_reason: str
    severity: SeverityLevel
    affected_scenario: str
    evidence_references: list[str]
    recommended_actions: list[str]
    suggested_configuration_changes: list[SuggestedConfigChange]
    verification_steps: list[str]
    assumptions: list[str]
    clarification_questions: list[str]


class BillingAnalysisResponse(BaseModel):
    """Full root cause analysis response including metadata and findings."""

    analysis_id: UUID
    execution_id: UUID
    status: str
    analysis_outcome: str | None = None
    generated_at: datetime
    completed_at: datetime | None = None
    model_name: str
    response_time_ms: int | None = None
    prompt_version: str
    findings: list[RootCauseFindingResponse] = Field(default_factory=list)
    assumptions: list[str] = Field(default_factory=list)
    clarification_questions: list[str] = Field(default_factory=list)
    error_message: str | None = None


class BillingAnalysisSummaryResponse(BaseModel):
    """Summary item for listing analyses of an execution."""

    analysis_id: UUID
    execution_id: UUID
    status: str
    analysis_outcome: str | None = None
    model_name: str
    prompt_version: str
    response_time_ms: int | None = None
    created_at: datetime
    completed_at: datetime | None = None
