from datetime import datetime
from typing import Any
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.schemas.billing_configuration import BillingConfiguration


def _strip_required_text(value: str, field_name: str) -> str:
    cleaned = value.strip()
    if not cleaned:
        raise ValueError(f"{field_name} must not be blank.")
    return cleaned


class TestSuiteCreate(BaseModel):
    """Request payload for creating a test suite under a project."""

    model_config = ConfigDict(extra="forbid")

    name: str = Field(min_length=1, max_length=150)
    billing_policy: str = Field(min_length=1)
    proposed_configuration: BillingConfiguration

    @field_validator("name")
    @classmethod
    def validate_name(cls, value: str) -> str:
        return _strip_required_text(value, "name")

    @field_validator("billing_policy")
    @classmethod
    def validate_billing_policy(cls, value: str) -> str:
        return _strip_required_text(value, "billing_policy")


class TestSuiteUpdate(BaseModel):
    """Request payload for updating a draft test suite."""

    model_config = ConfigDict(extra="forbid")

    name: str | None = Field(default=None, min_length=1, max_length=150)
    billing_policy: str | None = Field(default=None, min_length=1)
    proposed_configuration: BillingConfiguration | None = None

    @field_validator("name")
    @classmethod
    def validate_name(cls, value: str | None) -> str | None:
        if value is None:
            return None
        return _strip_required_text(value, "name")

    @field_validator("billing_policy")
    @classmethod
    def validate_billing_policy(cls, value: str | None) -> str | None:
        if value is None:
            return None
        return _strip_required_text(value, "billing_policy")


class TestSuiteResponse(BaseModel):
    """Response representation of a test suite."""

    model_config = ConfigDict(from_attributes=True)

    id: UUID
    project_id: UUID
    name: str
    billing_policy: str
    proposed_configuration: BillingConfiguration
    extracted_rules: dict[str, Any] | list[Any] | None = None
    clarification_questions: list[Any] | dict[str, Any] | None = None
    status: str
    approved_at: datetime | None = None
    created_at: datetime
    updated_at: datetime


class TestSuiteListResponse(BaseModel):
    """Paginated list of test suites."""

    items: list[TestSuiteResponse]
    total: int
    limit: int
    offset: int
