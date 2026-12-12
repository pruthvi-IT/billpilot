from collections.abc import Generator
import hashlib
import hmac
import json
import time
from types import SimpleNamespace
from unittest.mock import MagicMock, patch

from fastapi.testclient import TestClient
import pytest

from app.api.dependencies import get_current_user
from app.core.config import settings
from app.db.session import get_db
from app.main import app
from app.schemas.auth import UserProfileResponse
from tests.test_projects_and_suites import FakeSession


@pytest.fixture
def fake_db() -> Generator[FakeSession, None, None]:
    session = FakeSession()

    def override_get_db() -> Generator[FakeSession, None, None]:
        yield session

    app.dependency_overrides[get_db] = override_get_db
    app.dependency_overrides[get_current_user] = lambda: UserProfileResponse(
        email="engineering@example.com",
        name="CloudDesk Engineering",
        workspace="CloudDesk",
        account_type="demo",
    )
    try:
        yield session
    finally:
        app.dependency_overrides.clear()


client = TestClient(app)


def _sign_stripe_payload(payload_bytes: bytes, secret: str) -> str:
    timestamp = int(time.time())
    signed_payload = f"{timestamp}.{payload_bytes.decode('utf-8')}".encode("utf-8")
    signature = hmac.new(
        secret.encode("utf-8"), signed_payload, hashlib.sha256
    ).hexdigest()
    return f"t={timestamp},v1={signature}"


def test_sync_and_list_invoices_and_payable_endpoint(
    fake_db: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify invoice sync, hosted_invoice_url retrieval, and payment collection flag."""
    monkeypatch.setattr(settings, "stripe_billing_customer_id", "cus_paying_1")
    monkeypatch.setattr(settings, "stripe_billing_subscription_id", "sub_paying_1")
    monkeypatch.setattr(settings, "billing_payment_collection_enabled", False)

    open_inv = SimpleNamespace(
        id="in_metered_1",
        customer="cus_paying_1",
        subscription="sub_paying_1",
        status="open",
        currency="usd",
        amount_due=800,
        amount_paid=0,
        amount_remaining=800,
        hosted_invoice_url="https://invoice.stripe.com/i/acct_test/test_123",
        invoice_pdf="https://invoice.stripe.com/i/acct_test/test_123/pdf",
        payment_intent="pi_123",
        status_transitions=SimpleNamespace(paid_at=None),
        period_start=1796973020,
        period_end=1799651420,
        livemode=False,
    )
    mock_client = MagicMock()
    mock_client.list_customer_invoices.return_value = [open_inv]

    with patch(
        "app.services.billing_payment_service.StripeSandboxClient",
        return_value=mock_client,
    ):
        list_resp = client.get("/api/v1/billing/invoices?sync=true")
    assert list_resp.status_code == 200
    body = list_resp.json()
    assert body["total"] == 1
    assert body["open_count"] == 1
    assert body["items"][0]["hosted_invoice_url"].startswith("https://invoice.stripe.com/")

    # Disabled payment collection returns 409.
    assert client.post("/api/v1/billing/invoices/payable").status_code == 409

    # Enable payment collection -> returns open invoice without creating duplicates.
    monkeypatch.setattr(settings, "billing_payment_collection_enabled", True)
    with patch(
        "app.services.billing_payment_service.StripeSandboxClient",
        return_value=mock_client,
    ):
        payable_resp = client.post("/api/v1/billing/invoices/payable")
    assert payable_resp.status_code == 200
    assert payable_resp.json()["stripe_invoice_id"] == "in_metered_1"
    mock_client.finalize_invoice.assert_not_called()


def test_stripe_webhook_signature_verification_and_idempotency(
    fake_db: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify HMAC signature verification, invoice status update, and deduplication."""
    secret = "whsec_test_secret_12345"
    monkeypatch.setattr(settings, "stripe_webhook_secret", secret)
    monkeypatch.setattr(settings, "stripe_webhook_tolerance_seconds", 300)

    event_payload = {
        "id": "evt_test_paid_1",
        "object": "event",
        "type": "invoice.paid",
        "livemode": False,
        "data": {
            "object": {
                "id": "in_metered_1",
                "object": "invoice",
                "customer": "cus_paying_1",
                "subscription": "sub_paying_1",
                "status": "paid",
                "currency": "usd",
                "amount_due": 800,
                "amount_paid": 800,
                "amount_remaining": 0,
                "hosted_invoice_url": "https://invoice.stripe.com/i/acct_test/test_123",
                "status_transitions": {"paid_at": int(time.time())},
            }
        },
    }
    raw_body = json.dumps(event_payload).encode("utf-8")

    # Missing signature -> 400.
    assert (
        client.post("/api/v1/billing/webhooks/stripe", content=raw_body).status_code
        == 400
    )

    # Invalid signature -> 400.
    bad_resp = client.post(
        "/api/v1/billing/webhooks/stripe",
        content=raw_body,
        headers={"Stripe-Signature": "t=12345,v1=invalid"},
    )
    assert bad_resp.status_code == 400

    # Valid signature -> 200 and updates BillingInvoice in DB.
    valid_sig = _sign_stripe_payload(raw_body, secret)
    ok_resp = client.post(
        "/api/v1/billing/webhooks/stripe",
        content=raw_body,
        headers={"Stripe-Signature": valid_sig},
    )
    assert ok_resp.status_code == 200
    assert ok_resp.json()["status"] == "processed"
    assert ok_resp.json()["duplicate"] is False

    inv_resp = client.get("/api/v1/billing/invoices/in_metered_1")
    assert inv_resp.status_code == 200
    assert inv_resp.json()["status"] == "paid"
    assert inv_resp.json()["amount_paid_minor"] == 800
    assert inv_resp.json()["amount_remaining_minor"] == 0

    # Duplicate webhook event -> 200 duplicate=True without creating duplicate WebhookEvent.
    dup_resp = client.post(
        "/api/v1/billing/webhooks/stripe",
        content=raw_body,
        headers={"Stripe-Signature": valid_sig},
    )
    assert dup_resp.status_code == 200
    assert dup_resp.json()["duplicate"] is True
    assert len(fake_db.webhook_events) == 1
