from collections.abc import Callable
from datetime import UTC, datetime
import time
from typing import Any
from uuid import UUID

from app.core.config import settings
from app.integrations.stripe_client import (
    StripeRequestError,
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
    heartbeat: Callable[[], None] | None = None,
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
        if heartbeat is not None:
            heartbeat()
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


def _extract_id(value: Any) -> str | None:
    if value is None:
        return None
    if isinstance(value, str):
        cleaned = value.strip()
        return cleaned or None
    if isinstance(value, dict):
        return _extract_id(value.get("id"))
    return _extract_id(getattr(value, "id", None))


def _extract_invoice_subscription_id(detailed: Any) -> str | None:
    direct = _extract_id(getattr(detailed, "subscription", None))
    if direct:
        return direct
    parent = getattr(detailed, "parent", None)
    if parent is not None:
        sub_details = getattr(parent, "subscription_details", None)
        if sub_details is not None:
            from_parent = _extract_id(getattr(sub_details, "subscription", None))
            if from_parent:
                return from_parent
    lines_obj = getattr(detailed, "lines", None)
    raw_lines = getattr(lines_obj, "data", []) if lines_obj is not None else []
    for line in raw_lines:
        line_sub = _extract_id(getattr(line, "subscription", None))
        if line_sub:
            return line_sub
        line_parent = getattr(line, "parent", None)
        if line_parent is not None:
            sub_item = getattr(line_parent, "subscription_item_details", None)
            if sub_item is not None:
                from_line = _extract_id(getattr(sub_item, "subscription", None))
                if from_line:
                    return from_line
    return None


def _extract_subscription_period_end(subscription: Any) -> int | None:
    direct = getattr(subscription, "current_period_end", None)
    if isinstance(direct, int) and direct > 0:
        return direct
    items = getattr(subscription, "items", None)
    item_data = getattr(items, "data", None) if items is not None else None
    if isinstance(item_data, list):
        for item in item_data:
            item_end = getattr(item, "current_period_end", None)
            if isinstance(item_end, int) and item_end > 0:
                return item_end
    return None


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
        customer_id=_extract_id(getattr(detailed, "customer", None)),
        subscription_id=_extract_invoice_subscription_id(detailed),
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


def _emit_checkpoint(
    on_checkpoint: Callable[[dict[str, Any], str], None] | None,
    checkpoint_data: dict[str, Any],
    stage: str,
) -> None:
    if on_checkpoint is not None:
        on_checkpoint(dict(checkpoint_data), stage)


def run_simulation(
    client: StripeSandboxClient,
    *,
    execution_id: UUID,
    suite_name: str,
    proposed_config: BillingConfiguration,
    checkpoint: dict[str, Any] | None = None,
    on_checkpoint: Callable[[dict[str, Any], str], None] | None = None,
    heartbeat: Callable[[], None] | None = None,
) -> SimulationEvidence:
    """Execute or safely resume a Stripe Test Clock subscription lifecycle simulation."""
    cp: dict[str, Any] = dict(checkpoint or {})
    has_any_resource = any(
        cp.get(k)
        for k in (
            "test_clock_id",
            "customer_id",
            "product_id",
            "price_id",
            "subscription_id",
        )
    )
    has_all_core_resources = all(
        cp.get(k)
        for k in (
            "test_clock_id",
            "customer_id",
            "product_id",
            "price_id",
            "subscription_id",
            "frozen_start",
        )
    )

    if has_any_resource and not has_all_core_resources:
        raise StripeRequestError(
            "Incomplete Stripe simulation checkpoint cannot be safely reconciled without risking duplicate resources. Start a new execution."
        )

    if has_all_core_resources:
        clock_id = str(cp["test_clock_id"])
        customer_id = str(cp["customer_id"])
        product_id = str(cp["product_id"])
        price_id = str(cp["price_id"])
        coupon_id = str(cp["coupon_id"]) if cp.get("coupon_id") else None
        subscription_id = str(cp["subscription_id"])
        frozen_start = int(cp["frozen_start"])

        # Verify existing Test Clock and Subscription before resuming.
        _wait_for_test_clock_ready(client, clock_id, heartbeat=heartbeat)
        client.retrieve_subscription(subscription_id)
    else:
        frozen_start = int(time.time())
        clock = client.create_test_clock(
            frozen_time=frozen_start,
            name=f"BillPilot {suite_name}",
            execution_id=execution_id,
        )
        clock_id = clock.id
        cp["test_clock_id"] = clock_id
        cp["frozen_start"] = frozen_start
        _emit_checkpoint(on_checkpoint, cp, "provisioning_clock")

        customer = client.create_customer(
            test_clock_id=clock_id,
            name=f"BillPilot Customer {suite_name}",
            execution_id=execution_id,
        )
        customer_id = customer.id
        cp["customer_id"] = customer_id

        product = client.create_product(
            name=f"BillPilot {suite_name}",
            execution_id=execution_id,
        )
        product_id = product.id
        cp["product_id"] = product_id

        price = client.create_recurring_price(
            product_id=product_id,
            unit_amount=proposed_config.recurring_price_minor,
            currency=proposed_config.currency,
            interval=proposed_config.billing_interval,
            execution_id=execution_id,
        )
        price_id = price.id
        cp["price_id"] = price_id

        coupon_id = None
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
        cp["coupon_id"] = coupon_id

        subscription = client.create_subscription(
            customer_id=customer_id,
            price_id=price_id,
            quantity=proposed_config.quantity,
            trial_period_days=proposed_config.trial_days,
            coupon_id=coupon_id,
            execution_id=execution_id,
        )
        subscription_id = subscription.id
        cp["subscription_id"] = subscription_id
        _emit_checkpoint(on_checkpoint, cp, "creating_subscription")

    seen_invoice_ids: set[str] = set()
    if cp.get("initial_invoices") is not None:
        initial_invoices = [
            InvoiceEvidence.model_validate(item) for item in cp["initial_invoices"]
        ]
        seen_invoice_ids.update(
            inv.invoice_id for inv in initial_invoices if inv.invoice_id
        )
    else:
        initial_invoices = _collect_new_invoices(
            client, subscription_id, seen_invoice_ids
        )
        cp["initial_invoices"] = [
            inv.model_dump(mode="json") for inv in initial_invoices
        ]
        _emit_checkpoint(on_checkpoint, cp, "collecting_trial_invoice")

    if proposed_config.trial_days > 0:
        first_paid_target = (
            frozen_start
            + (proposed_config.trial_days * SECONDS_PER_DAY)
            + TRIAL_END_BUFFER_SECONDS
        )
        if cp.get("first_paid_invoices") is not None:
            first_paid_invoices = [
                InvoiceEvidence.model_validate(item)
                for item in cp["first_paid_invoices"]
            ]
            seen_invoice_ids.update(
                inv.invoice_id for inv in first_paid_invoices if inv.invoice_id
            )
        else:
            _emit_checkpoint(on_checkpoint, cp, "advancing_first_paid")
            client.advance_test_clock(
                test_clock_id=clock_id,
                frozen_time=first_paid_target,
                execution_id=execution_id,
                stage="first-paid",
            )
            _wait_for_test_clock_ready(client, clock_id, heartbeat=heartbeat)
            first_paid_invoices = _collect_new_invoices(
                client, subscription_id, seen_invoice_ids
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
            cp["first_paid_invoices"] = [
                inv.model_dump(mode="json") for inv in first_paid_invoices
            ]
            _emit_checkpoint(on_checkpoint, cp, "collecting_first_paid")
        renewal_base = first_paid_target
    else:
        first_paid_invoices = list(initial_invoices)
        renewal_base = frozen_start

    if cp.get("renewal_invoices") is not None:
        renewal_invoices = [
            InvoiceEvidence.model_validate(item) for item in cp["renewal_invoices"]
        ]
    else:
        sub_for_period = client.retrieve_subscription(subscription_id)
        stripe_period_end = _extract_subscription_period_end(sub_for_period)
        if stripe_period_end is not None and stripe_period_end >= renewal_base:
            renewal_target = stripe_period_end + TRIAL_END_BUFFER_SECONDS
        else:
            renewal_target = renewal_base + (RENEWAL_ADVANCE_DAYS * SECONDS_PER_DAY)
        _emit_checkpoint(on_checkpoint, cp, "advancing_renewal")
        client.advance_test_clock(
            test_clock_id=clock_id,
            frozen_time=renewal_target,
            execution_id=execution_id,
            stage="renewal",
        )
        _wait_for_test_clock_ready(client, clock_id, heartbeat=heartbeat)
        renewal_invoices = _collect_new_invoices(
            client, subscription_id, seen_invoice_ids
        )
        cp["renewal_invoices"] = [
            inv.model_dump(mode="json") for inv in renewal_invoices
        ]
        _emit_checkpoint(on_checkpoint, cp, "collecting_renewal")

    return SimulationEvidence(
        livemode=False,
        test_clock_id=clock_id,
        customer_id=customer_id,
        product_id=product_id,
        price_id=price_id,
        coupon_id=coupon_id,
        subscription_id=subscription_id,
        initial_invoices=initial_invoices,
        first_paid_invoices=first_paid_invoices,
        renewal_invoices=renewal_invoices,
        collected_at=datetime.now(UTC),
    )
