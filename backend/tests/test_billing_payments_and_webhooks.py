from collections.abc import Generator
from concurrent.futures import ThreadPoolExecutor
from datetime import UTC, datetime
import hashlib
import hmac
import json
import os
import threading
import time
from types import SimpleNamespace
from unittest.mock import MagicMock, patch
from uuid import uuid4

from fastapi.testclient import TestClient
import pytest
from sqlalchemy import create_engine, select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.orm import Session, sessionmaker

from app.api.dependencies import get_current_user
from app.core.config import settings
from app.db.base import Base
from app.db.session import get_db
from app.integrations.stripe_client import StripeTransientError
from app.main import app
from app.models.billing_invoice import BillingInvoice
from app.models.webhook_event import WebhookEvent
from app.schemas.auth import UserProfileResponse
from app.services import billing_payment_service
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


def _make_webhook_event(
    *,
    event_id: str,
    event_type: str,
    invoice_obj: dict | None = None,
    livemode: bool = False,
    created: int | None = None,
) -> bytes:
    payload: dict = {
        "id": event_id,
        "object": "event",
        "type": event_type,
        "livemode": livemode,
        "created": created if created is not None else int(time.time()),
        "data": {"object": invoice_obj} if invoice_obj is not None else {},
    }
    return json.dumps(payload).encode("utf-8")


def test_canonical_webhook_endpoint_and_sync_and_payable(
    fake_db: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify canonical webhook path, invoice sync, hosted_invoice_url retrieval, and payment flag."""
    monkeypatch.setattr(settings, "stripe_billing_customer_id", "cus_paying_1")
    monkeypatch.setattr(settings, "stripe_billing_subscription_id", "sub_paying_1")
    monkeypatch.setattr(settings, "billing_payment_collection_enabled", False)

    # Legacy path documented previously must not exist.
    assert client.post("/api/v1/webhooks/stripe", content=b"{}").status_code == 404

    open_inv = SimpleNamespace(
        id="in_metered_1",
        customer="cus_paying_1",
        subscription=None,
        parent=SimpleNamespace(
            subscription_details=SimpleNamespace(subscription="sub_paying_1")
        ),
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
    unrelated_inv = SimpleNamespace(
        id="in_sim_999",
        customer="cus_sim_other",
        subscription="sub_sim_other",
        status="open",
        currency="usd",
        amount_due=2900,
        amount_paid=0,
        amount_remaining=2900,
        hosted_invoice_url="https://invoice.stripe.com/i/acct_test/sim_999",
        livemode=False,
    )
    mock_client = MagicMock()
    mock_client.list_customer_invoices.return_value = [open_inv, unrelated_inv]

    with patch(
        "app.services.billing_payment_service.StripeSandboxClient",
        return_value=mock_client,
    ):
        list_resp = client.get("/api/v1/billing/invoices?sync=true")
    assert list_resp.status_code == 200
    body = list_resp.json()
    assert body["total"] == 1
    assert body["open_count"] == 1
    assert body["items"][0]["stripe_invoice_id"] == "in_metered_1"
    assert body["items"][0]["stripe_subscription_id"] == "sub_paying_1"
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


def test_missing_billing_config_and_stripe_api_failure_handling(
    fake_db: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify 503 when billing customer is unconfigured and 502 on Stripe API failures."""
    monkeypatch.setattr(settings, "stripe_billing_customer_id", None)
    assert client.get("/api/v1/billing/invoices?sync=false").status_code == 503
    assert client.get("/api/v1/billing/invoices/in_metered_1").status_code == 503

    monkeypatch.setattr(settings, "stripe_billing_customer_id", "cus_paying_1")
    monkeypatch.setattr(settings, "billing_payment_collection_enabled", True)
    mock_client = MagicMock()
    mock_client.list_customer_invoices.side_effect = StripeTransientError(
        "Stripe temporary outage"
    )
    with patch(
        "app.services.billing_payment_service.StripeSandboxClient",
        return_value=mock_client,
    ):
        resp = client.post("/api/v1/billing/invoices/payable")
    assert resp.status_code == 502


def test_stripe_webhook_validation_livemode_and_sequential_idempotency(
    fake_db: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify signature, payload, livemode rejection, and sequential duplicate idempotency."""
    secret = "whsec_test_secret_12345"
    monkeypatch.setattr(settings, "stripe_webhook_secret", secret)
    monkeypatch.setattr(settings, "stripe_webhook_tolerance_seconds", 300)
    monkeypatch.setattr(settings, "stripe_billing_customer_id", "cus_paying_1")
    monkeypatch.setattr(settings, "stripe_billing_subscription_id", "sub_paying_1")

    paid_raw = _make_webhook_event(
        event_id="evt_test_paid_1",
        event_type="invoice.paid",
        invoice_obj={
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
        },
    )

    # Missing signature -> 400.
    assert (
        client.post("/api/v1/billing/webhooks/stripe", content=paid_raw).status_code
        == 400
    )

    # Invalid signature -> 400.
    bad_resp = client.post(
        "/api/v1/billing/webhooks/stripe",
        content=paid_raw,
        headers={"Stripe-Signature": "t=12345,v1=invalid"},
    )
    assert bad_resp.status_code == 400

    # Malformed event ID -> 400.
    malformed_raw = _make_webhook_event(
        event_id="bad_id_no_prefix",
        event_type="invoice.paid",
        invoice_obj={"id": "in_metered_1", "object": "invoice"},
    )
    assert (
        client.post(
            "/api/v1/billing/webhooks/stripe",
            content=malformed_raw,
            headers={"Stripe-Signature": _sign_stripe_payload(malformed_raw, secret)},
        ).status_code
        == 400
    )

    # Live-mode event -> 400.
    live_raw = _make_webhook_event(
        event_id="evt_live_1",
        event_type="invoice.paid",
        livemode=True,
        invoice_obj={"id": "in_metered_1", "object": "invoice"},
    )
    assert (
        client.post(
            "/api/v1/billing/webhooks/stripe",
            content=live_raw,
            headers={"Stripe-Signature": _sign_stripe_payload(live_raw, secret)},
        ).status_code
        == 400
    )

    # Valid signature -> 200 and updates BillingInvoice in DB.
    valid_sig = _sign_stripe_payload(paid_raw, secret)
    ok_resp = client.post(
        "/api/v1/billing/webhooks/stripe",
        content=paid_raw,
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
        content=paid_raw,
        headers={"Stripe-Signature": valid_sig},
    )
    assert dup_resp.status_code == 200
    assert dup_resp.json()["duplicate"] is True
    assert len(fake_db.webhook_events) == 1


def test_out_of_order_webhooks_and_paid_state_preservation(
    fake_db: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify delayed invoice.finalized and older invoice.updated cannot regress paid state."""
    secret = "whsec_test_secret_12345"
    monkeypatch.setattr(settings, "stripe_webhook_secret", secret)
    monkeypatch.setattr(settings, "stripe_billing_customer_id", "cus_paying_1")
    monkeypatch.setattr(settings, "stripe_billing_subscription_id", "sub_paying_1")

    t_paid = int(time.time())
    t_finalized = t_paid - 60

    paid_raw = _make_webhook_event(
        event_id="evt_paid_first",
        event_type="invoice.paid",
        created=t_paid,
        invoice_obj={
            "id": "in_ooo_1",
            "object": "invoice",
            "customer": "cus_paying_1",
            "subscription": "sub_paying_1",
            "status": "paid",
            "currency": "usd",
            "amount_due": 600,
            "amount_paid": 600,
            "amount_remaining": 0,
            "hosted_invoice_url": "https://invoice.stripe.com/i/acct_test/ooo_1",
            "status_transitions": {"paid_at": t_paid},
        },
    )
    r1 = client.post(
        "/api/v1/billing/webhooks/stripe",
        content=paid_raw,
        headers={"Stripe-Signature": _sign_stripe_payload(paid_raw, secret)},
    )
    assert r1.status_code == 200

    delayed_finalized = _make_webhook_event(
        event_id="evt_finalized_late",
        event_type="invoice.finalized",
        created=t_finalized,
        invoice_obj={
            "id": "in_ooo_1",
            "object": "invoice",
            "customer": "cus_paying_1",
            "subscription": "sub_paying_1",
            "status": "open",
            "currency": "usd",
            "amount_due": 600,
            "amount_paid": 0,
            "amount_remaining": 600,
            "hosted_invoice_url": "https://invoice.stripe.com/i/acct_test/ooo_1",
            "status_transitions": {"paid_at": None},
        },
    )
    r2 = client.post(
        "/api/v1/billing/webhooks/stripe",
        content=delayed_finalized,
        headers={"Stripe-Signature": _sign_stripe_payload(delayed_finalized, secret)},
    )
    assert r2.status_code == 200

    inv = client.get("/api/v1/billing/invoices/in_ooo_1").json()
    assert inv["status"] == "paid"
    assert inv["amount_paid_minor"] == 600
    assert inv["amount_remaining_minor"] == 0
    assert inv["paid_at"] is not None


def test_unrelated_invoice_ignored_and_void_uncollectible_and_unsupported_events(
    fake_db: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify simulation invoices are ignored, voided/uncollectible supported, unsupported safe."""
    secret = "whsec_test_secret_12345"
    monkeypatch.setattr(settings, "stripe_webhook_secret", secret)
    monkeypatch.setattr(settings, "stripe_billing_customer_id", "cus_paying_1")
    monkeypatch.setattr(settings, "stripe_billing_subscription_id", "sub_paying_1")

    # Simulation customer invoice must be ignored and never added to billing_invoices.
    sim_raw = _make_webhook_event(
        event_id="evt_sim_ignore_1",
        event_type="invoice.paid",
        invoice_obj={
            "id": "in_sim_1",
            "object": "invoice",
            "customer": "cus_sim_temp",
            "subscription": "sub_sim_temp",
            "status": "paid",
            "currency": "usd",
            "amount_due": 2900,
            "amount_paid": 2900,
            "amount_remaining": 0,
        },
    )
    sim_resp = client.post(
        "/api/v1/billing/webhooks/stripe",
        content=sim_raw,
        headers={"Stripe-Signature": _sign_stripe_payload(sim_raw, secret)},
    )
    assert sim_resp.status_code == 200
    assert sim_resp.json()["status"] == "ignored"
    assert len(fake_db.billing_invoices) == 0

    # Voided invoice for paying customer is persisted.
    void_raw = _make_webhook_event(
        event_id="evt_void_1",
        event_type="invoice.voided",
        invoice_obj={
            "id": "in_void_1",
            "object": "invoice",
            "customer": "cus_paying_1",
            "subscription": "sub_paying_1",
            "status": "void",
            "currency": "usd",
            "amount_due": 400,
            "amount_paid": 0,
            "amount_remaining": 0,
        },
    )
    assert (
        client.post(
            "/api/v1/billing/webhooks/stripe",
            content=void_raw,
            headers={"Stripe-Signature": _sign_stripe_payload(void_raw, secret)},
        ).json()["status"]
        == "processed"
    )
    assert client.get("/api/v1/billing/invoices/in_void_1").json()["status"] == "void"

    # Uncollectible invoice for paying customer is persisted.
    uncoll_raw = _make_webhook_event(
        event_id="evt_uncoll_1",
        event_type="invoice.marked_uncollectible",
        invoice_obj={
            "id": "in_uncoll_1",
            "object": "invoice",
            "customer": "cus_paying_1",
            "subscription": "sub_paying_1",
            "status": "uncollectible",
            "currency": "usd",
            "amount_due": 400,
            "amount_paid": 0,
            "amount_remaining": 400,
        },
    )
    assert (
        client.post(
            "/api/v1/billing/webhooks/stripe",
            content=uncoll_raw,
            headers={"Stripe-Signature": _sign_stripe_payload(uncoll_raw, secret)},
        ).json()["status"]
        == "processed"
    )
    assert (
        client.get("/api/v1/billing/invoices/in_uncoll_1").json()["status"]
        == "uncollectible"
    )

    # Unsupported event is safely acknowledged as ignored without touching billing_invoices.
    unsup_raw = _make_webhook_event(
        event_id="evt_unsup_1",
        event_type="customer.subscription.updated",
        invoice_obj={"id": "sub_paying_1", "object": "subscription"},
    )
    unsup_resp = client.post(
        "/api/v1/billing/webhooks/stripe",
        content=unsup_raw,
        headers={"Stripe-Signature": _sign_stripe_payload(unsup_raw, secret)},
    )
    assert unsup_resp.status_code == 200
    assert unsup_resp.json()["status"] == "ignored"
    assert len(fake_db.billing_invoices) == 2


def test_webhook_db_rollback_and_retry_behavior(
    fake_db: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify transient DB error rolls back both invoice and webhook record so retry succeeds."""
    secret = "whsec_test_secret_12345"
    monkeypatch.setattr(settings, "stripe_webhook_secret", secret)
    monkeypatch.setattr(settings, "stripe_billing_customer_id", "cus_paying_1")
    monkeypatch.setattr(settings, "stripe_billing_subscription_id", "sub_paying_1")

    raw = _make_webhook_event(
        event_id="evt_retry_1",
        event_type="invoice.paid",
        invoice_obj={
            "id": "in_retry_1",
            "object": "invoice",
            "customer": "cus_paying_1",
            "subscription": "sub_paying_1",
            "status": "paid",
            "currency": "usd",
            "amount_due": 200,
            "amount_paid": 200,
            "amount_remaining": 0,
        },
    )
    sig = _sign_stripe_payload(raw, secret)

    fake_db.fail_on_commit = True
    fail_resp = client.post(
        "/api/v1/billing/webhooks/stripe",
        content=raw,
        headers={"Stripe-Signature": sig},
    )
    assert fail_resp.status_code == 500
    assert fake_db.rolled_back is True
    assert len(fake_db.webhook_events) == 0
    assert len(fake_db.billing_invoices) == 0

    # Retry succeeds and processes the event cleanly.
    fake_db.fail_on_commit = False
    ok_resp = client.post(
        "/api/v1/billing/webhooks/stripe",
        content=raw,
        headers={"Stripe-Signature": sig},
    )
    assert ok_resp.status_code == 200
    assert ok_resp.json()["duplicate"] is False
    assert ok_resp.json()["status"] == "processed"
    assert len(fake_db.webhook_events) == 1
    assert len(fake_db.billing_invoices) == 1


def test_concurrent_duplicate_integrity_conflict_returns_duplicate_200(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify IntegrityError on concurrent WebhookEvent insert rolls back and returns 200 duplicate=True."""
    secret = "whsec_test_secret_12345"
    monkeypatch.setattr(settings, "stripe_webhook_secret", secret)
    monkeypatch.setattr(settings, "stripe_billing_customer_id", "cus_paying_1")
    monkeypatch.setattr(settings, "stripe_billing_subscription_id", "sub_paying_1")

    existing_record = WebhookEvent(
        id=uuid4(),
        stripe_event_id="evt_race_1",
        event_type="invoice.paid",
        livemode=False,
        processing_status="processed",
        related_invoice_id="in_race_1",
        processed_at=datetime.now(UTC),
    )

    mock_db = MagicMock(spec=Session)
    # First scalar() (pre-check) -> None; second scalar() (after IntegrityError) -> existing_record.
    mock_db.scalar.side_effect = [None, None, existing_record]
    mock_db.commit.side_effect = IntegrityError("INSERT", {}, Exception("UniqueViolation"))

    raw = _make_webhook_event(
        event_id="evt_race_1",
        event_type="invoice.paid",
        invoice_obj={
            "id": "in_race_1",
            "object": "invoice",
            "customer": "cus_paying_1",
            "subscription": "sub_paying_1",
            "status": "paid",
            "currency": "usd",
            "amount_due": 200,
            "amount_paid": 200,
            "amount_remaining": 0,
        },
    )

    ack = billing_payment_service.process_stripe_webhook(
        mock_db,
        payload=raw,
        sig_header=_sign_stripe_payload(raw, secret),
    )
    mock_db.rollback.assert_called_once()
    assert ack.duplicate is True
    assert ack.status == "processed"


@pytest.mark.skipif(
    not os.getenv("TEST_DATABASE_URL"),
    reason="TEST_DATABASE_URL not set for live PostgreSQL concurrency integration test.",
)
def test_postgresql_concurrent_duplicate_webhooks(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """PostgreSQL integration test: concurrent identical webhooks persist exactly one WebhookEvent."""
    db_url = os.environ["TEST_DATABASE_URL"]
    engine = create_engine(db_url, pool_pre_ping=True)
    Base.metadata.create_all(engine)
    session_factory = sessionmaker(bind=engine, autoflush=False, autocommit=False)

    secret = "whsec_pg_concurrent_secret"
    monkeypatch.setattr(settings, "stripe_webhook_secret", secret)
    monkeypatch.setattr(settings, "stripe_billing_customer_id", "cus_pg_1")
    monkeypatch.setattr(settings, "stripe_billing_subscription_id", "sub_pg_1")

    event_id = f"evt_pg_concurrent_{uuid4().hex[:12]}"
    invoice_id = f"in_pg_concurrent_{uuid4().hex[:12]}"
    raw = _make_webhook_event(
        event_id=event_id,
        event_type="invoice.paid",
        invoice_obj={
            "id": invoice_id,
            "object": "invoice",
            "customer": "cus_pg_1",
            "subscription": "sub_pg_1",
            "status": "paid",
            "currency": "usd",
            "amount_due": 200,
            "amount_paid": 200,
            "amount_remaining": 0,
        },
    )
    sig = _sign_stripe_payload(raw, secret)
    barrier = threading.Barrier(4)

    def _worker() -> tuple[bool, str]:
        with session_factory() as db:
            barrier.wait(timeout=10)
            ack = billing_payment_service.process_stripe_webhook(
                db, payload=raw, sig_header=sig
            )
            return ack.duplicate, ack.status

    try:
        with ThreadPoolExecutor(max_workers=4) as pool:
            results = list(pool.map(lambda _: _worker(), range(4)))

        assert sum(1 for dup, _ in results if not dup) == 1
        assert sum(1 for dup, _ in results if dup) == 3

        with session_factory() as db:
            events = list(
                db.scalars(
                    select(WebhookEvent).where(WebhookEvent.stripe_event_id == event_id)
                ).all()
            )
            invoices = list(
                db.scalars(
                    select(BillingInvoice).where(
                        BillingInvoice.stripe_invoice_id == invoice_id
                    )
                ).all()
            )
            assert len(events) == 1
            assert len(invoices) == 1
            assert invoices[0].status == "paid"
    finally:
        with session_factory() as db:
            db.query(WebhookEvent).filter(
                WebhookEvent.stripe_event_id == event_id
            ).delete()
            db.query(BillingInvoice).filter(
                BillingInvoice.stripe_invoice_id == invoice_id
            ).delete()
            db.commit()
        engine.dispose()
