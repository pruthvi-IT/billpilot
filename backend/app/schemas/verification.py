from datetime import datetime
from typing import Any
from uuid import UUID

from pydantic import BaseModel, ConfigDict


class VerificationResultResponse(BaseModel):
    """Persisted deterministic financial verification result for one assertion."""

    model_config = ConfigDict(from_attributes=True)

    id: UUID
    execution_id: UUID
    scenario_id: UUID
    assertion_key: str
    expected_amount_minor: int | None = None
    actual_amount_minor: int | None = None
    difference_amount_minor: int | None = None
    currency: str
    status: str
    stripe_invoice_id: str | None = None
    evidence: dict[str, Any] | None = None
    explanation: str | None = None
    created_at: datetime
