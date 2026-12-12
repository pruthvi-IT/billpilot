from datetime import UTC, datetime
from typing import Any

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session
import stripe

from app.core.config import settings
from app.integrations.stripe_client import (
    StripeIntegrationError,
    StripeSandboxClient,
)
from app.models.billing_invoice import BillingInvoice
from app.models.webhook_event import WebhookEvent
from app.schemas.billing import (
    BillingInvoiceListResponse,
    BillingInvoiceResponse,
    WebhookAckResponse,
)

SUPPORTED_INVOICE_EVENTS = frozenset(
    {
        "invoice.paid",
        "invoice.payment_succeeded",
        "invoice.finalized",
        "invoice.payment_failed",
        "invoice.updated",
    }
)


def _field(obj: Any, key: str, default: Any = None) -> Any:
    if isinstance(obj, dict):
        return obj.get(key, default)
    return getattr(obj, key, default)


def _ts_to_datetime(ts: int | None) -> datetime | None:
    if ts is None:
        return None
    return datetime.fromtimestamp(int(ts), tz=UTC)


def _upsert_invoice_record(db: Session, raw_invoice: Any) -> BillingInvoice:
    stripe_invoice_id = str(_field(raw_invoice, "id", "") or "")
    if not stripe_invoice_id:
        raise ValueError("Stripe invoice is missing an ID.")

    existing = db.scalar(
        select(BillingInvoice).where(
            BillingInvoice.stripe_invoice_id == stripe_invoice_id
        )
    )
    status_val = str(_field(raw_invoice, "status", "draft") or "draft")
    currency = str(_field(raw_invoice, "currency", "usd") or "usd").upper()
    amount_due = int(_field(raw_invoice, "amount_due", 0) or 0)
    amount_paid = int(_field(raw_invoice, "amount_paid", 0) or 0)
    amount_remaining = int(_field(raw_invoice, "amount_remaining", 0) or 0)
    hosted_url = _field(raw_invoice, "hosted_invoice_url", None)
    invoice_pdf = _field(raw_invoice, "invoice_pdf", None)
    payment_intent = _field(raw_invoice, "payment_intent", None)
    if isinstance(payment_intent, dict):
        payment_intent = payment_intent.get("id")
    elif payment_intent is not None and not isinstance(payment_intent, str):
        payment_intent = getattr(payment_intent, "id", None)

    status_transitions = _field(raw_invoice, "status_transitions", None)
    paid_at_ts = (
        _field(status_transitions, "paid_at", None)
        if status_transitions is not None
        else None
    )
    paid_at = _ts_to_datetime(paid_at_ts)
    if paid_at is None and status_val == "paid":
        paid_at = datetime.now(UTC)

    period_start = _ts_to_datetime(_field(raw_invoice, "period_start", None))
    period_end = _ts_to_datetime(_field(raw_invoice, "period_end", None))
    customer_id = str(_field(raw_invoice, "customer", "") or "")
    subscription_id = _field(raw_invoice, "subscription", None)

    if existing is None:
        record = BillingInvoice(
            stripe_invoice_id=stripe_invoice_id,
            stripe_customer_id=customer_id,
            stripe_subscription_id=subscription_id,
            status=status_val,
            currency=currency,
            amount_due_minor=amount_due,
            amount_paid_minor=amount_paid,
            amount_remaining_minor=amount_remaining,
            hosted_invoice_url=hosted_url,
            invoice_pdf=invoice_pdf,
            payment_intent_id=payment_intent,
            paid_at=paid_at,
            period_start=period_start,
            period_end=period_end,
        )
        db.add(record)
        return record

    existing.status = status_val
    existing.currency = currency
    existing.amount_due_minor = amount_due
    existing.amount_paid_minor = amount_paid
    existing.amount_remaining_minor = amount_remaining
    if hosted_url:
        existing.hosted_invoice_url = hosted_url
    if invoice_pdf:
        existing.invoice_pdf = invoice_pdf
    if payment_intent:
        existing.payment_intent_id = payment_intent
    if paid_at is not None and existing.paid_at is None:
        existing.paid_at = paid_at
    if period_start is not None:
        existing.period_start = period_start
    if period_end is not None:
        existing.period_end = period_end
    return existing


def sync_customer_invoices(
    db: Session,
    client: StripeSandboxClient | None = None,
) -> list[BillingInvoice]:
    """Fetch actual Stripe invoices for the paying customer and persist them."""
    customer_id = (settings.stripe_billing_customer_id or "").strip()
    subscription_id = (settings.stripe_billing_subscription_id or "").strip() or None
    if not customer_id:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="STRIPE_BILLING_CUSTOMER_ID is not configured.",
        )

    try:
        sb_client = client or StripeSandboxClient(max_retries=settings.billing_max_retries)
        raw_invoices = sb_client.list_customer_invoices(
            customer_id=customer_id,
            subscription_id=subscription_id,
        )
    except StripeIntegrationError as exc:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail=str(exc),
        ) from exc

    records: list[BillingInvoice] = []
    for raw_inv in raw_invoices:
        if bool(_field(raw_inv, "livemode", False)):
            continue
        records.append(_upsert_invoice_record(db, raw_inv))

    try:
        db.commit()
        for rec in records:
            db.refresh(rec)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to persist synced Stripe invoices.",
        ) from exc

    return records


def list_billing_invoices(
    db: Session,
    *,
    sync_from_stripe: bool = True,
) -> BillingInvoiceListResponse:
    """List metered invoices for the paying customer."""
    if sync_from_stripe and (settings.stripe_billing_customer_id or "").strip():
        sync_customer_invoices(db)

    customer_id = (settings.stripe_billing_customer_id or "").strip()
    query = select(BillingInvoice).order_by(BillingInvoice.created_at.desc())
    if customer_id:
        query = query.where(BillingInvoice.stripe_customer_id == customer_id)

    items = list(db.scalars(query).all())
    paid = [i for i in items if i.status == "paid"]
    open_invs = [i for i in items if i.status == "open"]

    return BillingInvoiceListResponse(
        total=len(items),
        paid_count=len(paid),
        open_count=len(open_invs),
        total_paid_minor=sum(i.amount_paid_minor for i in paid),
        currency=settings.billing_currency,
        items=[BillingInvoiceResponse.model_validate(i) for i in items],
    )


def get_billing_invoice(db: Session, stripe_invoice_id: str) -> BillingInvoice:
    """Retrieve a persisted billing invoice by Stripe invoice ID."""
    invoice = db.scalar(
        select(BillingInvoice).where(
            BillingInvoice.stripe_invoice_id == stripe_invoice_id
        )
    )
    if invoice is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Billing invoice not found.",
        )
    return invoice


def get_or_prepare_payable_invoice(
    db: Session,
    client: StripeSandboxClient | None = None,
) -> BillingInvoice:
    """Return an open payable invoice with hosted_invoice_url for the paying customer."""
    if not settings.billing_payment_collection_enabled:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Billing payment collection is currently disabled.",
        )

    sb_client = client or StripeSandboxClient(max_retries=settings.billing_max_retries)
    records = sync_customer_invoices(db, client=sb_client)

    open_invoices = [
        inv for inv in records if inv.status == "open" and inv.hosted_invoice_url
    ]
    if open_invoices:
        return open_invoices[0]

    draft_invoices = [inv for inv in records if inv.status == "draft"]
    if draft_invoices and settings.billing_demo_invoice_finalization_enabled:
        try:
            finalized = sb_client.finalize_invoice(draft_invoices[0].stripe_invoice_id)
        except StripeIntegrationError as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail=str(exc),
            ) from exc

        updated = _upsert_invoice_record(db, finalized)
        try:
            db.commit()
            db.refresh(updated)
        except SQLAlchemyError as exc:
            db.rollback()
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Failed to persist finalized invoice.",
            ) from exc
        return updated

    raise HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="No open payable metered invoice is available for the paying customer.",
    )


def process_stripe_webhook(
    db: Session,
    *,
    payload: bytes,
    sig_header: str | None,
) -> WebhookAckResponse:
    """Verify Stripe webhook signature, deduplicate, and update invoice payment status."""
    webhook_secret = (settings.stripe_webhook_secret or "").strip()
    if not webhook_secret:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="STRIPE_WEBHOOK_SECRET is not configured.",
        )
    if not sig_header:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Missing Stripe-Signature header.",
        )

    try:
        event = StripeSandboxClient.verify_webhook_event(
            payload=payload,
            sig_header=sig_header,
            webhook_secret=webhook_secret,
            tolerance_seconds=settings.stripe_webhook_tolerance_seconds,
        )
    except (ValueError, stripe.SignatureVerificationError) as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid Stripe webhook signature or payload.",
        ) from exc

    event_id = str(_field(event, "id", "") or "")
    event_type = str(_field(event, "type", "") or "")
    livemode = bool(_field(event, "livemode", False))

    if livemode:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Live-mode webhook events are not accepted in sandbox mode.",
        )

    existing_event = db.scalar(
        select(WebhookEvent).where(WebhookEvent.stripe_event_id == event_id)
    )
    if existing_event is not None:
        return WebhookAckResponse(
            received=True,
            event_id=event_id,
            event_type=event_type,
            status=existing_event.processing_status,
            duplicate=True,
        )

    related_invoice_id: str | None = None
    processing_status = "ignored"

    if event_type in SUPPORTED_INVOICE_EVENTS:
        data_obj = _field(event, "data", None)
        invoice_obj = _field(data_obj, "object", None) if data_obj is not None else None
        if invoice_obj is not None:
            inv_record = _upsert_invoice_record(db, invoice_obj)
            related_invoice_id = inv_record.stripe_invoice_id
            processing_status = "processed"

    webhook_record = WebhookEvent(
        stripe_event_id=event_id,
        event_type=event_type,
        livemode=livemode,
        processing_status=processing_status,
        related_invoice_id=related_invoice_id,
        processed_at=datetime.now(UTC),
    )
    db.add(webhook_record)

    try:
        db.commit()
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to persist Stripe webhook event.",
        ) from exc

    return WebhookAckResponse(
        received=True,
        event_id=event_id,
        event_type=event_type,
        status=processing_status,
        duplicate=False,
    )
