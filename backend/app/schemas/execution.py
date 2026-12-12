from datetime import datetime
from typing import Any
from uuid import UUID

from pydantic import BaseModel, ConfigDict


class TestExecutionResponse(BaseModel):
    """Response representation of a test execution."""

    model_config = ConfigDict(from_attributes=True)

    id: UUID
    test_suite_id: UUID
    status: str
    current_stage: str | None = None
    attempt_count: int = 0
    input_snapshot: dict[str, Any]
    stripe_test_clock_id: str | None = None
    stripe_customer_id: str | None = None
    stripe_subscription_id: str | None = None
    started_at: datetime | None = None
    completed_at: datetime | None = None
    error_message: str | None = None
    created_at: datetime
    updated_at: datetime


class TestExecutionListResponse(BaseModel):
    """Paginated list of test executions for a test suite."""

    items: list[TestExecutionResponse]
    total: int
    limit: int
    offset: int
