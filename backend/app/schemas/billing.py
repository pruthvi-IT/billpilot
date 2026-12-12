from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field


class BillingConfigCheckResult(BaseModel):
    """Individual validation check result for Stripe billing configuration."""

    name: str
    passed: bool
    detail: str


class BillingConfigValidationResponse(BaseModel):
    """Overall validation status for BillPilot's Stripe Billing Meter setup."""

    valid: bool
    livemode: bool = False
    usage_reporting_enabled: bool
    meter_event_name: str
    unit_price_minor: int
    currency: str
    checks: list[BillingConfigCheckResult] = Field(default_factory=list)


class UsageEventResponse(BaseModel):
    """Persisted usage-based monetization record for an execution."""

    model_config = ConfigDict(from_attributes=True)

    id: UUID
    execution_id: UUID
    stripe_customer_id: str
    stripe_event_identifier: str
    meter_event_name: str
    quantity: int
    unit_price_minor: int
    currency: str
    status: str
    retry_count: int
    last_error: str | None = None
    reported_at: datetime | None = None
    created_at: datetime
    updated_at: datetime


class UsageSummaryResponse(BaseModel):
    """Summary of usage-based billing events."""

    total_events: int
    reported_count: int
    pending_count: int
    failed_count: int
    total_reported_amount_minor: int
    currency: str
    items: list[UsageEventResponse]


class BillingInvoicePreviewLine(BaseModel):
    """Line item from Stripe upcoming invoice preview."""

    description: str | None = None
    quantity: int | None = None
    amount_minor: int
    currency: str


class BillingInvoicePreviewResponse(BaseModel):
    """Upcoming metered invoice preview for the paying BillPilot customer."""

    customer_id: str
    subscription_id: str
    currency: str
    amount_due_minor: int
    subtotal_minor: int
    total_minor: int
    period_start: int | None = None
    period_end: int | None = None
    lines: list[BillingInvoicePreviewLine] = Field(default_factory=list)


class BillingInvoiceResponse(BaseModel):
    """Persisted Stripe metered invoice details for payment collection."""

    model_config = ConfigDict(from_attributes=True)

    id: UUID
    stripe_invoice_id: str
    stripe_customer_id: str
    stripe_subscription_id: str | None = None
    status: str
    currency: str
    amount_due_minor: int
    amount_paid_minor: int
    amount_remaining_minor: int
    hosted_invoice_url: str | None = None
    invoice_pdf: str | None = None
    payment_intent_id: str | None = None
    paid_at: datetime | None = None
    period_start: datetime | None = None
    period_end: datetime | None = None
    created_at: datetime
    updated_at: datetime


class BillingInvoiceListResponse(BaseModel):
    """Summary list of Stripe metered invoices for the paying customer."""

    total: int
    paid_count: int
    open_count: int
    total_paid_minor: int
    currency: str
    items: list[BillingInvoiceResponse]


class WebhookAckResponse(BaseModel):
    """Acknowledgement returned by the Stripe webhook endpoint."""

    received: bool = True
    event_id: str
    event_type: str
    status: str
    duplicate: bool = False
