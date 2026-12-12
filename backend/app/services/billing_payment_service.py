from datetime import UTC, datetime
import logging
from typing import Any

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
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

logger = logging.getLogger(__name__)

SUPPORTED_INVOICE_EVENTS = frozenset(
    {
        "invoice.finalized",
        "invoice.paid",
        "invoice.payment_succeeded",
        "invoice.payment_failed",
        "invoice.updated",
        "invoice.voided",
        "invoice.marked_uncollectible",
    }
)

_INVOICE_STATUS_RANK: dict[str, int] = {
    "draft": 0,
    "open": 1,
    "void": 2,
    "uncollectible": 2,
    "paid": 3,
}


def _field(obj: Any, key: str, default: Any = None) -> Any:
    if isinstance(obj, dict):
        return obj.get(key, default)
    return getattr(obj, key, default)


def _ts_to_datetime(ts: int | float | None) -> datetime | None:
    if ts is None:
        return None
    return datetime.fromtimestamp(int(ts), tz=UTC)


def _extract_id(value: Any) -> str | None:
    if value is None:
        return None
    if isinstance(value, str):
        cleaned = value.strip()
        return cleaned or None
    if isinstance(value, dict):
        return _extract_id(value.get("id"))
    return _extract_id(getattr(value, "id", None))


def _extract_customer_id(raw_invoice: Any) -> str:
    return _extract_id(_field(raw_invoice, "customer", None)) or ""


def _extract_subscription_id(raw_invoice: Any) -> str | None:
    """Extract subscription ID across legacy and 2025+ Stripe API invoice shapes."""
    direct = _extract_id(_field(raw_invoice, "subscription", None))
    if direct:
        return direct

    parent = _field(raw_invoice, "parent", None)
    if parent is not None:
        sub_details = _field(parent, "subscription_details", None)
        if sub_details is not None:
            from_parent = _extract_id(_field(sub_details, "subscription", None))
            if from_parent:
                return from_parent

    lines = _field(raw_invoice, "lines", None)
    line_items = _field(lines, "data", None) if lines is not None else None
    if isinstance(line_items, list):
        for item in line_items:
            line_sub = _extract_id(_field(item, "subscription", None))
            if line_sub:
                return line_sub
            line_parent = _field(item, "parent", None)
            if line_parent is not None:
                sub_item_details = _field(
                    line_parent, "subscription_item_details", None
                )
                if sub_item_details is not None:
                    from_line_parent = _extract_id(
                        _field(sub_item_details, "subscription", None)
                    )
                    if from_line_parent:
                        return from_line_parent
    return None


def _extract_payment_intent_id(raw_invoice: Any) -> str | None:
    direct = _extract_id(_field(raw_invoice, "payment_intent", None))
    if direct:
        return direct

    payments = _field(raw_invoice, "payments", None)
    payment_items = _field(payments, "data", None) if payments is not None else None
    if isinstance(payment_items, list):
        for item in payment_items:
            payment_obj = _field(item, "payment", None)
            if payment_obj is not None:
                pi = _extract_id(_field(payment_obj, "payment_intent", None))
                if pi:
                    return pi
    return None


def _require_billing_account_config() -> tuple[str, str | None]:
    customer_id = (settings.stripe_billing_customer_id or "").strip()
    if not customer_id:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="STRIPE_BILLING_CUSTOMER_ID is not configured.",
        )
    subscription_id = (settings.stripe_billing_subscription_id or "").strip() or None
    return customer_id, subscription_id


def _is_configured_billing_invoice(
    raw_invoice: Any,
    *,
    customer_id: str,
    subscription_id: str | None,
) -> bool:
    inv_customer = _extract_customer_id(raw_invoice)
    if not inv_customer or inv_customer != customer_id:
        return False

    if subscription_id is not None:
        inv_subscription = _extract_subscription_id(raw_invoice)
        if inv_subscription != subscription_id:
            return False

    return True


def _validate_event_envelope(event: Any) -> tuple[str, str, bool, datetime | None]:
    event_id = _field(event, "id", None)
    event_type = _field(event, "type", None)
    livemode = _field(event, "livemode", False)
    created_ts = _field(event, "created", None)

    if (
        not isinstance(event_id, str)
        or not event_id.strip()
        or len(event_id) > 255
        or any(ch.isspace() for ch in event_id)
        or not event_id.startswith("evt_")
    ):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Malformed Stripe webhook event ID.",
        )

    if (
        not isinstance(event_type, str)
        or not event_type.strip()
        or len(event_type) > 100
    ):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Malformed Stripe webhook event type.",
        )

    if bool(livemode):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Live-mode webhook events are not accepted in sandbox mode.",
        )

    event_created_at: datetime | None = None
    if created_ts is not None:
        try:
            event_created_at = _ts_to_datetime(int(created_ts))
        except (TypeError, ValueError) as exc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Malformed Stripe webhook event timestamp.",
            ) from exc

    return event_id.strip(), event_type.strip(), False, event_created_at


def _reconcile_invoice_record(
    db: Session,
    raw_invoice: Any,
    *,
    event_created_at: datetime | None = None,
    lock_row: bool = False,
) -> BillingInvoice:
    stripe_invoice_id = _extract_id(_field(raw_invoice, "id", None)) or ""
    if not stripe_invoice_id:
        raise ValueError("Stripe invoice is missing an ID.")

    stmt = select(BillingInvoice).where(
        BillingInvoice.stripe_invoice_id == stripe_invoice_id
    )
    if lock_row:
        stmt = stmt.with_for_update()
    existing = db.scalar(stmt)

    incoming_status = str(_field(raw_invoice, "status", "draft") or "draft").lower()
    currency = str(_field(raw_invoice, "currency", "usd") or "usd").upper()
    amount_due = int(_field(raw_invoice, "amount_due", 0) or 0)
    amount_paid = int(_field(raw_invoice, "amount_paid", 0) or 0)
    amount_remaining = int(_field(raw_invoice, "amount_remaining", 0) or 0)
    hosted_url = _field(raw_invoice, "hosted_invoice_url", None)
    invoice_pdf = _field(raw_invoice, "invoice_pdf", None)
    payment_intent = _extract_payment_intent_id(raw_invoice)

    status_transitions = _field(raw_invoice, "status_transitions", None)
    paid_at_ts = (
        _field(status_transitions, "paid_at", None)
        if status_transitions is not None
        else None
    )
    incoming_paid_at = _ts_to_datetime(paid_at_ts)
    if incoming_paid_at is None and incoming_status == "paid":
        incoming_paid_at = datetime.now(UTC)

    period_start = _ts_to_datetime(_field(raw_invoice, "period_start", None))
    period_end = _ts_to_datetime(_field(raw_invoice, "period_end", None))
    customer_id = _extract_customer_id(raw_invoice)
    subscription_id = _extract_subscription_id(raw_invoice)

    if existing is None:
        record = BillingInvoice(
            stripe_invoice_id=stripe_invoice_id,
            stripe_customer_id=customer_id,
            stripe_subscription_id=subscription_id,
            status=incoming_status,
            currency=currency,
            amount_due_minor=amount_due,
            amount_paid_minor=amount_paid,
            amount_remaining_minor=amount_remaining,
            hosted_invoice_url=hosted_url,
            invoice_pdf=invoice_pdf,
            payment_intent_id=payment_intent,
            paid_at=incoming_paid_at,
            period_start=period_start,
            period_end=period_end,
            last_stripe_event_created_at=event_created_at,
        )
        db.add(record)
        return record

    # Always enrich missing static references if available.
    if hosted_url and not existing.hosted_invoice_url:
        existing.hosted_invoice_url = hosted_url
    if invoice_pdf and not existing.invoice_pdf:
        existing.invoice_pdf = invoice_pdf
    if payment_intent and not existing.payment_intent_id:
        existing.payment_intent_id = payment_intent
    if subscription_id and not existing.stripe_subscription_id:
        existing.stripe_subscription_id = subscription_id
    if period_start is not None and existing.period_start is None:
        existing.period_start = period_start
    if period_end is not None and existing.period_end is None:
        existing.period_end = period_end

    existing_status = (existing.status or "draft").lower()
    existing_rank = _INVOICE_STATUS_RANK.get(existing_status, 0)
    incoming_rank = _INVOICE_STATUS_RANK.get(incoming_status, 0)

    # Protect terminal states against out-of-order regression.
    if existing_status == "paid" and incoming_status != "paid":
        return existing
    if existing_status == "void" and incoming_status != "void":
        return existing
    if existing_status == "uncollectible" and incoming_status in ("draft", "open"):
        return existing

    # Protect newer state/amounts against older same-or-lower-rank events.
    is_stale_event = (
        event_created_at is not None
        and existing.last_stripe_event_created_at is not None
        and event_created_at < existing.last_stripe_event_created_at
    )
    if is_stale_event and incoming_rank <= existing_rank:
        return existing

    if incoming_rank < existing_rank:
        return existing

    existing.status = incoming_status
    existing.currency = currency
    existing.amount_due_minor = amount_due
    if existing_status == "paid" and incoming_status == "paid":
        existing.amount_paid_minor = max(existing.amount_paid_minor, amount_paid)
        existing.amount_remaining_minor = min(
            existing.amount_remaining_minor, amount_remaining
        )
    else:
        existing.amount_paid_minor = amount_paid
        existing.amount_remaining_minor = amount_remaining

    if hosted_url:
        existing.hosted_invoice_url = hosted_url
    if invoice_pdf:
        existing.invoice_pdf = invoice_pdf
    if payment_intent:
        existing.payment_intent_id = payment_intent
    if incoming_paid_at is not None and existing.paid_at is None:
        existing.paid_at = incoming_paid_at
    if period_start is not None:
        existing.period_start = period_start
    if period_end is not None:
        existing.period_end = period_end
    if event_created_at is not None and (
        existing.last_stripe_event_created_at is None
        or event_created_at > existing.last_stripe_event_created_at
    ):
        existing.last_stripe_event_created_at = event_created_at

    return existing


def sync_customer_invoices(
    db: Session,
    client: StripeSandboxClient | None = None,
) -> list[BillingInvoice]:
    """Fetch actual Stripe invoices for the paying customer and persist them."""
    customer_id, subscription_id = _require_billing_account_config()

    try:
        sb_client = client or StripeSandboxClient(
            max_retries=settings.billing_max_retries
        )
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
        if not _is_configured_billing_invoice(
            raw_inv,
            customer_id=customer_id,
            subscription_id=subscription_id,
        ):
            continue
        records.append(_reconcile_invoice_record(db, raw_inv, lock_row=True))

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
    """List metered invoices for the configured paying customer."""
    customer_id, subscription_id = _require_billing_account_config()

    if sync_from_stripe:
        sync_customer_invoices(db)

    query = (
        select(BillingInvoice)
        .where(BillingInvoice.stripe_customer_id == customer_id)
        .order_by(BillingInvoice.created_at.desc())
    )
    if subscription_id is not None:
        query = query.where(BillingInvoice.stripe_subscription_id == subscription_id)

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
    """Retrieve a persisted billing invoice belonging to the configured billing account."""
    customer_id, subscription_id = _require_billing_account_config()

    stmt = select(BillingInvoice).where(
        BillingInvoice.stripe_invoice_id == stripe_invoice_id,
        BillingInvoice.stripe_customer_id == customer_id,
    )
    if subscription_id is not None:
        stmt = stmt.where(BillingInvoice.stripe_subscription_id == subscription_id)

    invoice = db.scalar(stmt)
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

    customer_id, subscription_id = _require_billing_account_config()
    sb_client = client or StripeSandboxClient(max_retries=settings.billing_max_retries)
    records = sync_customer_invoices(db, client=sb_client)

    open_invoices = [
        inv
        for inv in records
        if inv.status == "open"
        and inv.amount_remaining_minor > 0
        and inv.hosted_invoice_url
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

        if bool(_field(finalized, "livemode", False)) or not _is_configured_billing_invoice(
            finalized,
            customer_id=customer_id,
            subscription_id=subscription_id,
        ):
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Finalized Stripe invoice does not match configured billing account.",
            )

        updated = _reconcile_invoice_record(db, finalized)
        try:
            db.commit()
            db.refresh(updated)
        except SQLAlchemyError as exc:
            db.rollback()
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Failed to persist finalized invoice.",
            ) from exc

        if updated.status == "open" and updated.hosted_invoice_url:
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
    """Verify Stripe webhook signature, deduplicate, and reconcile invoice status atomically."""
    webhook_secret = (settings.stripe_webhook_secret or "").strip()
    if not webhook_secret:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="STRIPE_WEBHOOK_SECRET is not configured.",
        )
    if not payload or not sig_header or not sig_header.strip():
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Missing Stripe-Signature header or empty payload.",
        )

    try:
        event = StripeSandboxClient.verify_webhook_event(
            payload=payload,
            sig_header=sig_header.strip(),
            webhook_secret=webhook_secret,
            tolerance_seconds=settings.stripe_webhook_tolerance_seconds,
        )
    except (ValueError, stripe.SignatureVerificationError) as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid Stripe webhook signature or payload.",
        ) from exc

    event_id, event_type, livemode, event_created_at = _validate_event_envelope(event)
    customer_id, subscription_id = _require_billing_account_config()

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
    error_message: str | None = None

    if event_type in SUPPORTED_INVOICE_EVENTS:
        data_obj = _field(event, "data", None)
        invoice_obj = _field(data_obj, "object", None) if data_obj is not None else None
        if invoice_obj is None:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Malformed Stripe invoice webhook payload.",
            )

        obj_type = _field(invoice_obj, "object", "invoice")
        if obj_type is not None and obj_type != "invoice":
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Unexpected Stripe webhook object type for invoice event.",
            )

        if bool(_field(invoice_obj, "livemode", False)):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Live-mode invoice object rejected in sandbox mode.",
            )

        invoice_id = _extract_id(_field(invoice_obj, "id", None))
        if not invoice_id or len(invoice_id) > 255:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Stripe invoice payload is missing a valid ID.",
            )

        related_invoice_id = invoice_id
        if _is_configured_billing_invoice(
            invoice_obj,
            customer_id=customer_id,
            subscription_id=subscription_id,
        ):
            _reconcile_invoice_record(
                db,
                invoice_obj,
                event_created_at=event_created_at,
                lock_row=True,
            )
            processing_status = "processed"
        else:
            processing_status = "ignored"
            error_message = "Ignored invoice outside configured billing account."

    webhook_record = WebhookEvent(
        stripe_event_id=event_id,
        event_type=event_type,
        livemode=livemode,
        processing_status=processing_status,
        related_invoice_id=related_invoice_id,
        error_message=error_message,
        processed_at=datetime.now(UTC),
    )
    db.add(webhook_record)

    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        existing_after_conflict = db.scalar(
            select(WebhookEvent).where(WebhookEvent.stripe_event_id == event_id)
        )
        if existing_after_conflict is not None:
            logger.info(
                "Duplicate Stripe webhook event acknowledged after concurrent commit: event_id=%s event_type=%s",
                event_id,
                event_type,
            )
            return WebhookAckResponse(
                received=True,
                event_id=event_id,
                event_type=event_type,
                status=existing_after_conflict.processing_status,
                duplicate=True,
            )
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to persist Stripe webhook event.",
        )
    except SQLAlchemyError as exc:
        db.rollback()
        logger.error(
            "Database error persisting Stripe webhook event: event_id=%s event_type=%s",
            event_id,
            event_type,
        )
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to persist Stripe webhook event.",
        ) from exc

    logger.info(
        "Processed Stripe webhook event: event_id=%s event_type=%s status=%s invoice_id=%s",
        event_id,
        event_type,
        processing_status,
        related_invoice_id,
    )
    return WebhookAckResponse(
        received=True,
        event_id=event_id,
        event_type=event_type,
        status=processing_status,
        duplicate=False,
    )
