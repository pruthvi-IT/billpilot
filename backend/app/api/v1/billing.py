from uuid import UUID

from fastapi import APIRouter, Depends, Header, Query, Request, status
from sqlalchemy.orm import Session

from app.api.dependencies import get_current_user
from app.db.session import get_db
from app.schemas.billing import (
    BillingConfigValidationResponse,
    BillingInvoiceListResponse,
    BillingInvoicePreviewResponse,
    BillingInvoiceResponse,
    UsageEventResponse,
    UsageSummaryResponse,
    WebhookAckResponse,
)
from app.services import (
    billing_account_service,
    billing_payment_service,
    usage_billing_service,
)

router = APIRouter(prefix="/billing", tags=["Billing"])


@router.get(
    "/validate",
    response_model=BillingConfigValidationResponse,
    status_code=status.HTTP_200_OK,
    dependencies=[Depends(get_current_user)],
)
def validate_billing_configuration() -> BillingConfigValidationResponse:
    """Validate configured Stripe Billing Meter, Price, Customer, and Subscription."""
    return billing_account_service.validate_billing_configuration()


@router.get(
    "/invoice-preview",
    response_model=BillingInvoicePreviewResponse,
    status_code=status.HTTP_200_OK,
    dependencies=[Depends(get_current_user)],
)
def get_billing_invoice_preview() -> BillingInvoicePreviewResponse:
    """Retrieve the upcoming Stripe invoice preview for the paying customer."""
    return billing_account_service.get_billing_invoice_preview()


@router.get(
    "/usage",
    response_model=UsageSummaryResponse,
    status_code=status.HTTP_200_OK,
    dependencies=[Depends(get_current_user)],
)
def list_usage_events(
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
) -> UsageSummaryResponse:
    """List recorded billable usage events and aggregate totals."""
    return usage_billing_service.list_usage_events(db, limit=limit, offset=offset)


@router.get(
    "/executions/{execution_id}/usage",
    response_model=UsageEventResponse,
    status_code=status.HTTP_200_OK,
    dependencies=[Depends(get_current_user)],
)
def get_execution_usage(
    execution_id: UUID,
    db: Session = Depends(get_db),
) -> UsageEventResponse:
    """Retrieve the billable usage event for a specific test execution."""
    event = usage_billing_service.get_usage_event_for_execution(db, execution_id)
    return UsageEventResponse.model_validate(event)


@router.post(
    "/executions/{execution_id}/report-usage",
    response_model=UsageEventResponse,
    status_code=status.HTTP_200_OK,
    dependencies=[Depends(get_current_user)],
)
def report_execution_usage(
    execution_id: UUID,
    db: Session = Depends(get_db),
) -> UsageEventResponse:
    """Record or retry usage-based billing reporting for an eligible execution."""
    event = usage_billing_service.record_and_report_usage_for_execution(
        db,
        execution_id,
        raise_on_ineligible=True,
    )
    assert event is not None
    return UsageEventResponse.model_validate(event)


@router.get(
    "/invoices",
    response_model=BillingInvoiceListResponse,
    status_code=status.HTTP_200_OK,
    dependencies=[Depends(get_current_user)],
)
def list_billing_invoices(
    sync: bool = Query(default=True),
    db: Session = Depends(get_db),
) -> BillingInvoiceListResponse:
    """List and optionally sync actual Stripe metered invoices for the paying customer."""
    return billing_payment_service.list_billing_invoices(db, sync_from_stripe=sync)


@router.get(
    "/invoices/{stripe_invoice_id}",
    response_model=BillingInvoiceResponse,
    status_code=status.HTTP_200_OK,
    dependencies=[Depends(get_current_user)],
)
def get_billing_invoice(
    stripe_invoice_id: str,
    db: Session = Depends(get_db),
) -> BillingInvoiceResponse:
    """Retrieve a specific Stripe metered invoice and its payment status."""
    invoice = billing_payment_service.get_billing_invoice(db, stripe_invoice_id)
    return BillingInvoiceResponse.model_validate(invoice)


@router.post(
    "/invoices/payable",
    response_model=BillingInvoiceResponse,
    status_code=status.HTTP_200_OK,
    dependencies=[Depends(get_current_user)],
)
def get_payable_invoice(
    db: Session = Depends(get_db),
) -> BillingInvoiceResponse:
    """Obtain an open payable metered invoice with Stripe-hosted payment URL."""
    invoice = billing_payment_service.get_or_prepare_payable_invoice(db)
    return BillingInvoiceResponse.model_validate(invoice)


@router.post(
    "/webhooks/stripe",
    response_model=WebhookAckResponse,
    status_code=status.HTTP_200_OK,
)
async def handle_stripe_webhook(
    request: Request,
    stripe_signature: str | None = Header(default=None, alias="Stripe-Signature"),
    db: Session = Depends(get_db),
) -> WebhookAckResponse:
    """Verify and process incoming Stripe webhook events idempotently."""
    payload = await request.body()
    return billing_payment_service.process_stripe_webhook(
        db,
        payload=payload,
        sig_header=stripe_signature,
    )
