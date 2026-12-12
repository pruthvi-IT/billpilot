from typing import Any

from fastapi import HTTPException, status

from app.core.config import settings
from app.integrations.stripe_client import StripeIntegrationError, StripeSandboxClient
from app.schemas.billing import (
    BillingConfigCheckResult,
    BillingConfigValidationResponse,
    BillingInvoicePreviewLine,
    BillingInvoicePreviewResponse,
)


def validate_billing_configuration(
    client: StripeSandboxClient | None = None,
) -> BillingConfigValidationResponse:
    """Validate Stripe Billing Meter, Price, Customer, and Subscription configuration."""
    checks: list[BillingConfigCheckResult] = []

    if client is None:
        try:
            client = StripeSandboxClient(max_retries=settings.billing_max_retries)
            checks.append(
                BillingConfigCheckResult(
                    name="stripe_credentials",
                    passed=True,
                    detail="Test-mode Stripe credentials validated.",
                )
            )
        except StripeIntegrationError as exc:
            checks.append(
                BillingConfigCheckResult(
                    name="stripe_credentials",
                    passed=False,
                    detail=str(exc),
                )
            )
            return _build_validation_response(checks)
    else:
        checks.append(
            BillingConfigCheckResult(
                name="stripe_credentials",
                passed=True,
                detail="Test-mode Stripe credentials validated.",
            )
        )

    meter_id = (settings.stripe_billing_meter_id or "").strip()
    price_id = (settings.stripe_billing_price_id or "").strip()
    customer_id = (settings.stripe_billing_customer_id or "").strip()
    subscription_id = (settings.stripe_billing_subscription_id or "").strip()

    missing = [
        name
        for name, val in (
            ("STRIPE_BILLING_METER_ID", meter_id),
            ("STRIPE_BILLING_PRICE_ID", price_id),
            ("STRIPE_BILLING_CUSTOMER_ID", customer_id),
            ("STRIPE_BILLING_SUBSCRIPTION_ID", subscription_id),
        )
        if not val
    ]
    if missing:
        checks.append(
            BillingConfigCheckResult(
                name="billing_resource_ids_configured",
                passed=False,
                detail=f"Missing required environment settings: {', '.join(missing)}.",
            )
        )
        return _build_validation_response(checks)

    checks.append(
        BillingConfigCheckResult(
            name="billing_resource_ids_configured",
            passed=True,
            detail="All billing resource identifiers are configured.",
        )
    )

    _validate_meter(client, meter_id, checks)
    _validate_price(client, price_id, meter_id, checks)
    _validate_customer(client, customer_id, checks)
    _validate_subscription(client, subscription_id, customer_id, price_id, checks)

    return _build_validation_response(checks)


def _validate_meter(
    client: StripeSandboxClient,
    meter_id: str,
    checks: list[BillingConfigCheckResult],
) -> None:
    try:
        meter = client.retrieve_billing_meter(meter_id)
    except StripeIntegrationError as exc:
        checks.append(
            BillingConfigCheckResult(
                name="billing_meter", passed=False, detail=str(exc)
            )
        )
        return

    livemode = bool(getattr(meter, "livemode", False))
    status = getattr(meter, "status", None)
    event_name = getattr(meter, "event_name", None)
    agg = getattr(meter, "default_aggregation", None)
    formula = getattr(agg, "formula", None) if agg is not None else None

    if livemode:
        checks.append(
            BillingConfigCheckResult(
                name="billing_meter",
                passed=False,
                detail="Billing meter must be in test mode.",
            )
        )
        return
    if status != "active":
        checks.append(
            BillingConfigCheckResult(
                name="billing_meter",
                passed=False,
                detail=f"Billing meter is not active (status={status}).",
            )
        )
        return
    if event_name != settings.stripe_billing_meter_event_name:
        checks.append(
            BillingConfigCheckResult(
                name="billing_meter",
                passed=False,
                detail=(
                    f"Meter event_name '{event_name}' does not match "
                    f"'{settings.stripe_billing_meter_event_name}'."
                ),
            )
        )
        return
    if formula != "sum":
        checks.append(
            BillingConfigCheckResult(
                name="billing_meter",
                passed=False,
                detail=f"Meter aggregation must be 'sum' (got '{formula}').",
            )
        )
        return

    checks.append(
        BillingConfigCheckResult(
            name="billing_meter",
            passed=True,
            detail="Billing meter is active, sum-aggregated, and matches event name.",
        )
    )


def _validate_price(
    client: StripeSandboxClient,
    price_id: str,
    meter_id: str,
    checks: list[BillingConfigCheckResult],
) -> None:
    try:
        price = client.retrieve_price(price_id)
    except StripeIntegrationError as exc:
        checks.append(
            BillingConfigCheckResult(
                name="billing_price", passed=False, detail=str(exc)
            )
        )
        return

    livemode = bool(getattr(price, "livemode", False))
    active = bool(getattr(price, "active", False))
    currency = str(getattr(price, "currency", "") or "").upper()
    unit_amount = getattr(price, "unit_amount", None)
    recurring = getattr(price, "recurring", None)
    usage_type = getattr(recurring, "usage_type", None) if recurring else None
    interval = getattr(recurring, "interval", None) if recurring else None
    price_meter = getattr(recurring, "meter", None) if recurring else None

    errors: list[str] = []
    if livemode:
        errors.append("must be in test mode")
    if not active:
        errors.append("price is not active")
    if currency != settings.billing_currency.upper():
        errors.append(f"currency is '{currency}', expected '{settings.billing_currency}'")
    if unit_amount != settings.billing_unit_price_minor:
        errors.append(
            f"unit_amount is {unit_amount}, expected {settings.billing_unit_price_minor}"
        )
    if usage_type != "metered":
        errors.append(f"usage_type is '{usage_type}', expected 'metered'")
    if interval != "month":
        errors.append(f"interval is '{interval}', expected 'month'")
    if price_meter != meter_id:
        errors.append(f"price meter '{price_meter}' does not match '{meter_id}'")

    if errors:
        checks.append(
            BillingConfigCheckResult(
                name="billing_price",
                passed=False,
                detail="; ".join(errors),
            )
        )
        return

    checks.append(
        BillingConfigCheckResult(
            name="billing_price",
            passed=True,
            detail="Metered monthly $2.00 USD price verified.",
        )
    )


def _extract_metadata(resource: Any) -> dict[str, Any]:
    raw = getattr(resource, "metadata", None)
    if raw is None:
        return {}
    if isinstance(raw, dict):
        return raw
    if hasattr(raw, "to_dict"):
        return raw.to_dict()
    return {}


def _validate_customer(
    client: StripeSandboxClient,
    customer_id: str,
    checks: list[BillingConfigCheckResult],
) -> None:
    try:
        customer = client.retrieve_customer(customer_id)
    except StripeIntegrationError as exc:
        checks.append(
            BillingConfigCheckResult(
                name="billing_customer", passed=False, detail=str(exc)
            )
        )
        return

    livemode = bool(getattr(customer, "livemode", False))
    deleted = bool(getattr(customer, "deleted", False))
    test_clock = getattr(customer, "test_clock", None)
    metadata = _extract_metadata(customer)

    if livemode or deleted:
        checks.append(
            BillingConfigCheckResult(
                name="billing_customer",
                passed=False,
                detail="Paying customer must exist in test mode and not be deleted.",
            )
        )
        return
    if test_clock is not None or "billpilot_execution_id" in metadata:
        checks.append(
            BillingConfigCheckResult(
                name="billing_customer",
                passed=False,
                detail="Paying customer must not be an isolated simulation customer.",
            )
        )
        return

    checks.append(
        BillingConfigCheckResult(
            name="billing_customer",
            passed=True,
            detail="Paying customer exists and is separate from simulation customers.",
        )
    )


def _validate_subscription(
    client: StripeSandboxClient,
    subscription_id: str,
    customer_id: str,
    price_id: str,
    checks: list[BillingConfigCheckResult],
) -> None:
    try:
        sub = client.retrieve_subscription(subscription_id)
    except StripeIntegrationError as exc:
        checks.append(
            BillingConfigCheckResult(
                name="billing_subscription", passed=False, detail=str(exc)
            )
        )
        return

    livemode = bool(getattr(sub, "livemode", False))
    sub_customer = getattr(sub, "customer", None)
    sub_status = getattr(sub, "status", None)
    metadata = _extract_metadata(sub)
    items_obj = getattr(sub, "items", None)
    raw_items = getattr(items_obj, "data", []) if items_obj is not None else []
    item_price_ids = {
        getattr(getattr(item, "price", None), "id", None) for item in raw_items
    }

    errors: list[str] = []
    if livemode:
        errors.append("must be in test mode")
    if sub_customer != customer_id:
        errors.append("subscription does not belong to configured paying customer")
    if sub_status not in {"active", "trialing"}:
        errors.append(f"subscription status '{sub_status}' is not eligible for usage")
    if "billpilot_execution_id" in metadata:
        errors.append("subscription must not be an isolated simulation subscription")
    if price_id not in item_price_ids:
        errors.append("subscription does not contain the configured metered price")

    if errors:
        checks.append(
            BillingConfigCheckResult(
                name="billing_subscription",
                passed=False,
                detail="; ".join(errors),
            )
        )
        return

    checks.append(
        BillingConfigCheckResult(
            name="billing_subscription",
            passed=True,
            detail="Active metered subscription verified for paying customer.",
        )
    )


def _build_validation_response(
    checks: list[BillingConfigCheckResult],
) -> BillingConfigValidationResponse:
    return BillingConfigValidationResponse(
        valid=all(c.passed for c in checks),
        livemode=False,
        usage_reporting_enabled=settings.billing_usage_reporting_enabled,
        meter_event_name=settings.stripe_billing_meter_event_name,
        unit_price_minor=settings.billing_unit_price_minor,
        currency=settings.billing_currency,
        checks=checks,
    )


def get_billing_invoice_preview(
    client: StripeSandboxClient | None = None,
) -> BillingInvoicePreviewResponse:
    """Retrieve the upcoming Stripe metered invoice preview for the paying customer."""
    customer_id = (settings.stripe_billing_customer_id or "").strip()
    subscription_id = (settings.stripe_billing_subscription_id or "").strip()
    if not customer_id or not subscription_id:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="STRIPE_BILLING_CUSTOMER_ID and STRIPE_BILLING_SUBSCRIPTION_ID must be configured.",
        )

    try:
        sb_client = client or StripeSandboxClient(max_retries=settings.billing_max_retries)
        preview = sb_client.retrieve_upcoming_invoice_preview(
            customer_id=customer_id,
            subscription_id=subscription_id,
        )
    except StripeIntegrationError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=str(exc),
        ) from exc

    lines_obj = getattr(preview, "lines", None)
    raw_lines = getattr(lines_obj, "data", []) if lines_obj is not None else []
    lines = [
        BillingInvoicePreviewLine(
            description=getattr(line, "description", None),
            quantity=getattr(line, "quantity", None),
            amount_minor=int(getattr(line, "amount", 0) or 0),
            currency=str(getattr(line, "currency", "usd") or "usd").upper(),
        )
        for line in raw_lines
    ]

    return BillingInvoicePreviewResponse(
        customer_id=customer_id,
        subscription_id=subscription_id,
        currency=str(getattr(preview, "currency", "usd") or "usd").upper(),
        amount_due_minor=int(getattr(preview, "amount_due", 0) or 0),
        subtotal_minor=int(getattr(preview, "subtotal", 0) or 0),
        total_minor=int(getattr(preview, "total", 0) or 0),
        period_start=getattr(preview, "period_start", None),
        period_end=getattr(preview, "period_end", None),
        lines=lines,
    )
