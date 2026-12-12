from datetime import datetime

from pydantic import BaseModel, Field


class InvoiceLineItemEvidence(BaseModel):
    """Line item details captured from a simulated Stripe invoice."""

    line_id: str | None = None
    description: str | None = None
    amount_minor: int
    currency: str
    period_start: int | None = None
    period_end: int | None = None


class InvoiceEvidence(BaseModel):
    """Invoice evidence captured from a simulated Stripe subscription."""

    invoice_id: str
    customer_id: str | None = None
    subscription_id: str | None = None
    status: str | None = None
    amount_due_minor: int
    amount_paid_minor: int
    subtotal_minor: int
    total_minor: int
    currency: str
    billing_reason: str | None = None
    created: int | None = None
    livemode: bool = False
    lines: list[InvoiceLineItemEvidence] = Field(default_factory=list)


class SimulationEvidence(BaseModel):
    """Collected Stripe sandbox simulation evidence for an execution."""

    livemode: bool = False
    test_clock_id: str
    customer_id: str
    product_id: str
    price_id: str
    coupon_id: str | None = None
    subscription_id: str
    initial_invoices: list[InvoiceEvidence] = Field(default_factory=list)
    first_paid_invoices: list[InvoiceEvidence] = Field(default_factory=list)
    renewal_invoices: list[InvoiceEvidence] = Field(default_factory=list)
    collected_at: datetime
