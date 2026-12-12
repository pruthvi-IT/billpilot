from datetime import UTC, datetime
import time
from typing import Any
from uuid import UUID

from app.core.config import settings
from app.integrations.stripe_client import (
    StripeSandboxClient,
    StripeSimulationTimeoutError,
)
from app.schemas.billing_configuration import BillingConfiguration
from app.schemas.stripe_evidence import (
    InvoiceEvidence,
    InvoiceLineItemEvidence,
    SimulationEvidence,
)

SECONDS_PER_DAY = 86400
TRIAL_END_BUFFER_SECONDS = 3600
RENEWAL_ADVANCE_DAYS = 32


def _wait_for_test_clock_ready(
    client: StripeSandboxClient,
    test_clock_id: str,
    *,
    timeout_seconds: float | None = None,
    poll_interval_seconds: float | None = None,
) -> Any:
    """Poll Stripe Test Clock until its status becomes 'ready' or timeout expires."""
    timeout = (
        timeout_seconds
        if timeout_seconds is not None
        else settings.stripe_simulation_timeout_seconds
    )
    poll_interval = (
        poll_interval_seconds
        if poll_interval_seconds is not None
        else settings.stripe_poll_interval_seconds
    )
    deadline = time.monotonic() + timeout

    while True:
        clock = client.retrieve_test_clock(test_clock_id)
        status = getattr(clock, "status", None)
        if status == "ready":
            return clock
        if status == "internal_failure":
            raise StripeSimulationTimeoutError(
                "Stripe Test Clock encountered an internal failure."
            )
        if time.monotonic() >= deadline:
            raise StripeSimulationTimeoutError(
                "Timed out waiting for Stripe Test Clock advancement."
            )
        time.sleep(poll_interval)


def _to_invoice_evidence(client: StripeSandboxClient, raw_invoice: Any) -> InvoiceEvidence:
    invoice_id = raw_invoice if isinstance(raw_invoice, str) else getattr(raw_invoice, "id", "")
    detailed = client.retrieve_invoice(invoice_id) if invoice_id else raw_invoice

    lines_obj = getattr(detailed, "lines", None)
    raw_lines = getattr(lines_obj, "data", []) if lines_obj is not None else []
    line_items: list[InvoiceLineItemEvidence] = []
    for line in raw_lines:
        period = getattr(line, "period", None)
        line_items.append(
            InvoiceLineItemEvidence(
                line_id=getattr(line, "id", None),
                description=getattr(line, "description", None),
                amount_minor=int(getattr(line, "amount", 0) or 0),
                currency=str(getattr(line, "currency", "usd") or "usd").upper(),
                period_start=getattr(period, "start", None) if period else None,
                period_end=getattr(period, "end", None) if period else None,
            )
        )

    return InvoiceEvidence(
        invoice_id=invoice_id,
        customer_id=getattr(detailed, "customer", None),
        subscription_id=getattr(detailed, "subscription", None),
        status=getattr(detailed, "status", None),
        amount_due_minor=int(getattr(detailed, "amount_due", 0) or 0),
        amount_paid_minor=int(getattr(detailed, "amount_paid", 0) or 0),
        subtotal_minor=int(getattr(detailed, "subtotal", 0) or 0),
        total_minor=int(getattr(detailed, "total", 0) or 0),
        currency=str(getattr(detailed, "currency", "usd") or "usd").upper(),
        billing_reason=getattr(detailed, "billing_reason", None),
        created=getattr(detailed, "created", None),
        livemode=bool(getattr(detailed, "livemode", False)),
        lines=line_items,
    )


def _collect_new_invoices(
    client: StripeSandboxClient,
    subscription_id: str,
    seen_invoice_ids: set[str],
) -> list[InvoiceEvidence]:
    raw_invoices = client.list_subscription_invoices(subscription_id)
    collected: list[InvoiceEvidence] = []
    for inv in raw_invoices:
        inv_id = getattr(inv, "id", None)
        if not inv_id or inv_id in seen_invoice_ids:
            continue
        seen_invoice_ids.add(inv_id)
        collected.append(_to_invoice_evidence(client, inv))
    return collected


def run_simulation(
    client: StripeSandboxClient,
    *,
    execution_id: UUID,
    suite_name: str,
    proposed_config: BillingConfiguration,
) -> SimulationEvidence:
    """Execute a full Stripe Test Clock subscription lifecycle simulation."""
    frozen_start = int(time.time())

    clock = client.create_test_clock(
        frozen_time=frozen_start,
        name=f"BillPilot {suite_name}",
        execution_id=execution_id,
    )
    customer = client.create_customer(
        test_clock_id=clock.id,
        name=f"BillPilot Customer {suite_name}",
        execution_id=execution_id,
    )
    product = client.create_product(
        name=f"BillPilot {suite_name}",
        execution_id=execution_id,
    )
    price = client.create_recurring_price(
        product_id=product.id,
        unit_amount=proposed_config.recurring_price_minor,
        currency=proposed_config.currency,
        interval=proposed_config.billing_interval,
        execution_id=execution_id,
    )

    coupon_id: str | None = None
    if proposed_config.discount_enabled:
        duration = (
            "once" if proposed_config.discount_duration_months == 1 else "repeating"
        )
        coupon = client.create_coupon(
            percent_off=proposed_config.discount_percent,
            duration=duration,
            duration_in_months=(
                proposed_config.discount_duration_months
                if duration == "repeating"
                else None
            ),
            execution_id=execution_id,
        )
        coupon_id = coupon.id

    subscription = client.create_subscription(
        customer_id=customer.id,
        price_id=price.id,
        quantity=proposed_config.quantity,
        trial_period_days=proposed_config.trial_days,
        coupon_id=coupon_id,
        execution_id=execution_id,
    )

    seen_invoice_ids: set[str] = set()
    initial_invoices = _collect_new_invoices(
        client, subscription.id, seen_invoice_ids
    )

    if proposed_config.trial_days > 0:
        first_paid_target = (
            frozen_start
            + (proposed_config.trial_days * SECONDS_PER_DAY)
            + TRIAL_END_BUFFER_SECONDS
        )
        client.advance_test_clock(
            test_clock_id=clock.id,
            frozen_time=first_paid_target,
            execution_id=execution_id,
            stage="first-paid",
        )
        _wait_for_test_clock_ready(client, clock.id)
        first_paid_invoices = _collect_new_invoices(
            client, subscription.id, seen_invoice_ids
        )
        for idx, inv in enumerate(first_paid_invoices):
            if inv.status == "open" and inv.invoice_id:
                client.pay_invoice_out_of_band(
                    invoice_id=inv.invoice_id,
                    execution_id=execution_id,
                )
                first_paid_invoices[idx] = _to_invoice_evidence(
                    client, inv.invoice_id
                )
        renewal_base = first_paid_target
    else:
        first_paid_invoices = list(initial_invoices)
        renewal_base = frozen_start

    renewal_target = renewal_base + (RENEWAL_ADVANCE_DAYS * SECONDS_PER_DAY)
    client.advance_test_clock(
        test_clock_id=clock.id,
        frozen_time=renewal_target,
        execution_id=execution_id,
        stage="renewal",
    )
    _wait_for_test_clock_ready(client, clock.id)
    renewal_invoices = _collect_new_invoices(
        client, subscription.id, seen_invoice_ids
    )

    return SimulationEvidence(
        livemode=False,
        test_clock_id=clock.id,
        customer_id=customer.id,
        product_id=product.id,
        price_id=price.id,
        coupon_id=coupon_id,
        subscription_id=subscription.id,
        initial_invoices=initial_invoices,
        first_paid_invoices=first_paid_invoices,
        renewal_invoices=renewal_invoices,
        collected_at=datetime.now(UTC),
    )
