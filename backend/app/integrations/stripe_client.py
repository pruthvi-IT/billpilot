import time
from typing import Any, Callable, TypeVar
from uuid import UUID

import stripe
from stripe import StripeClient

from app.core.config import settings

T = TypeVar("T")


class StripeIntegrationError(Exception):
    """Base exception for Stripe sandbox integration errors."""


class StripeConfigError(StripeIntegrationError):
    """Raised when Stripe secret key is missing, invalid, or live-mode."""


class StripeAuthError(StripeIntegrationError):
    """Raised when Stripe rejects authentication."""


class StripeRequestError(StripeIntegrationError):
    """Raised on non-retryable Stripe request errors."""


class StripeTransientError(StripeIntegrationError):
    """Raised on transient Stripe API/network failures."""


class StripeSimulationTimeoutError(StripeIntegrationError):
    """Raised when Test Clock advancement exceeds the configured timeout."""


def validate_stripe_test_key(api_key: str | None) -> str:
    """Validate that the configured Stripe secret key is a test-mode key."""
    key = (api_key or "").strip()
    if not key:
        raise StripeConfigError("STRIPE_SECRET_KEY is not configured.")
    if key.startswith(("sk_live_", "rk_live_")):
        raise StripeConfigError(
            "Live-mode Stripe keys are rejected. Only test-mode keys are permitted."
        )
    if not key.startswith(("sk_test_", "rk_test_")):
        raise StripeConfigError(
            "Unsupported STRIPE_SECRET_KEY format. Expected a Stripe test-mode key."
        )
    return key


def _assert_test_mode(resource: Any, resource_name: str) -> None:
    livemode = getattr(resource, "livemode", None)
    if livemode is True:
        raise StripeConfigError(
            f"Stripe {resource_name} was unexpectedly created in live mode."
        )


class StripeSandboxClient:
    """Reusable Stripe SDK client for isolated test-clock billing simulations."""

    def __init__(
        self,
        api_key: str | None = None,
        *,
        max_retries: int | None = None,
        timeout_seconds: float = 30.0,
    ) -> None:
        resolved_key = validate_stripe_test_key(
            api_key if api_key is not None else settings.stripe_secret_key
        )
        self._max_retries = (
            max_retries if max_retries is not None else settings.stripe_max_retries
        )
        self._client = StripeClient(
            api_key=resolved_key,
            http_client=stripe.RequestsClient(timeout=timeout_seconds),
            max_network_retries=0,
        )

    def _call_with_retry(self, fn: Callable[[], T]) -> T:
        last_error: Exception | None = None
        for attempt in range(self._max_retries + 1):
            try:
                return fn()
            except (stripe.AuthenticationError, stripe.PermissionError) as exc:
                raise StripeAuthError("Stripe authentication failed.") from exc
            except stripe.InvalidRequestError as exc:
                raise StripeRequestError(
                    f"Stripe rejected request: {exc.user_message or 'invalid parameters'}"
                ) from exc
            except (stripe.APIConnectionError, stripe.RateLimitError, stripe.APIError) as exc:
                last_error = exc
                if attempt < self._max_retries:
                    time.sleep(0.5 * (2**attempt))
            except (TimeoutError, ConnectionError, OSError) as exc:
                last_error = exc
                if attempt < self._max_retries:
                    time.sleep(0.5 * (2**attempt))

        raise StripeTransientError("Stripe API request failed after retries.") from last_error

    def create_test_clock(
        self,
        *,
        frozen_time: int,
        name: str,
        execution_id: UUID,
    ) -> Any:
        clock = self._call_with_retry(
            lambda: self._client.v1.test_helpers.test_clocks.create(
                params={"frozen_time": frozen_time, "name": name[:120]},
                options={"idempotency_key": f"bp-{execution_id}-clock-create"},
            )
        )
        _assert_test_mode(clock, "test_clock")
        return clock

    def retrieve_test_clock(self, test_clock_id: str) -> Any:
        return self._call_with_retry(
            lambda: self._client.v1.test_helpers.test_clocks.retrieve(test_clock_id)
        )

    def advance_test_clock(
        self,
        *,
        test_clock_id: str,
        frozen_time: int,
        execution_id: UUID,
        stage: str,
    ) -> Any:
        return self._call_with_retry(
            lambda: self._client.v1.test_helpers.test_clocks.advance(
                test_clock_id,
                params={"frozen_time": frozen_time},
                options={"idempotency_key": f"bp-{execution_id}-clock-advance-{stage}"},
            )
        )

    def create_customer(
        self,
        *,
        test_clock_id: str,
        name: str,
        execution_id: UUID,
    ) -> Any:
        customer = self._call_with_retry(
            lambda: self._client.v1.customers.create(
                params={
                    "name": name[:120],
                    "test_clock": test_clock_id,
                    "payment_method": "pm_card_visa",
                    "invoice_settings": {"default_payment_method": "pm_card_visa"},
                    "metadata": {"billpilot_execution_id": str(execution_id)},
                },
                options={"idempotency_key": f"bp-{execution_id}-customer-create"},
            )
        )
        _assert_test_mode(customer, "customer")
        return customer

    def create_product(self, *, name: str, execution_id: UUID) -> Any:
        product = self._call_with_retry(
            lambda: self._client.v1.products.create(
                params={
                    "name": name[:120],
                    "metadata": {"billpilot_execution_id": str(execution_id)},
                },
                options={"idempotency_key": f"bp-{execution_id}-product-create"},
            )
        )
        _assert_test_mode(product, "product")
        return product

    def create_recurring_price(
        self,
        *,
        product_id: str,
        unit_amount: int,
        currency: str,
        interval: str,
        execution_id: UUID,
    ) -> Any:
        price = self._call_with_retry(
            lambda: self._client.v1.prices.create(
                params={
                    "product": product_id,
                    "unit_amount": unit_amount,
                    "currency": currency.lower(),
                    "recurring": {"interval": interval},
                    "metadata": {"billpilot_execution_id": str(execution_id)},
                },
                options={"idempotency_key": f"bp-{execution_id}-price-create"},
            )
        )
        _assert_test_mode(price, "price")
        return price

    def create_coupon(
        self,
        *,
        percent_off: int,
        duration: str,
        duration_in_months: int | None,
        execution_id: UUID,
    ) -> Any:
        params: dict[str, Any] = {
            "percent_off": percent_off,
            "duration": duration,
            "metadata": {"billpilot_execution_id": str(execution_id)},
        }
        if duration == "repeating" and duration_in_months is not None:
            params["duration_in_months"] = duration_in_months

        coupon = self._call_with_retry(
            lambda: self._client.v1.coupons.create(
                params=params,
                options={"idempotency_key": f"bp-{execution_id}-coupon-create"},
            )
        )
        _assert_test_mode(coupon, "coupon")
        return coupon

    def create_subscription(
        self,
        *,
        customer_id: str,
        price_id: str,
        quantity: int,
        trial_period_days: int,
        coupon_id: str | None,
        execution_id: UUID,
    ) -> Any:
        params: dict[str, Any] = {
            "customer": customer_id,
            "items": [{"price": price_id, "quantity": quantity}],
            "metadata": {"billpilot_execution_id": str(execution_id)},
        }
        if trial_period_days > 0:
            params["trial_period_days"] = trial_period_days
        if coupon_id:
            params["discounts"] = [{"coupon": coupon_id}]

        subscription = self._call_with_retry(
            lambda: self._client.v1.subscriptions.create(
                params=params,
                options={"idempotency_key": f"bp-{execution_id}-subscription-create"},
            )
        )
        _assert_test_mode(subscription, "subscription")
        return subscription

    def update_subscription_discounts(
        self,
        *,
        subscription_id: str,
        coupon_id: str | None,
        execution_id: UUID,
        stage: str = "update",
    ) -> Any:
        discounts = [{"coupon": coupon_id}] if coupon_id else []
        return self._call_with_retry(
            lambda: self._client.v1.subscriptions.update(
                subscription_id,
                params={"discounts": discounts},
                options={
                    "idempotency_key": f"bp-{execution_id}-subscription-discount-{stage}"
                },
            )
        )

    def retrieve_subscription(self, subscription_id: str) -> Any:
        return self._call_with_retry(
            lambda: self._client.v1.subscriptions.retrieve(subscription_id)
        )

    def list_subscription_invoices(self, subscription_id: str) -> list[Any]:
        invoices = self._call_with_retry(
            lambda: self._client.v1.invoices.list(
                params={"subscription": subscription_id, "limit": 20}
            )
        )
        return list(getattr(invoices, "data", []) or [])

    def retrieve_invoice(self, invoice_id: str) -> Any:
        return self._call_with_retry(
            lambda: self._client.v1.invoices.retrieve(
                invoice_id,
                params={"expand": ["lines.data"]},
            )
        )

    def pay_invoice_out_of_band(
        self,
        *,
        invoice_id: str,
        execution_id: UUID,
    ) -> Any:
        return self._call_with_retry(
            lambda: self._client.v1.invoices.pay(
                invoice_id,
                params={"paid_out_of_band": True},
                options={
                    "idempotency_key": f"bp-{execution_id}-invoice-pay-{invoice_id}"
                },
            )
        )

    def retrieve_billing_meter(self, meter_id: str) -> Any:
        return self._call_with_retry(
            lambda: self._client.v1.billing.meters.retrieve(meter_id)
        )

    def retrieve_price(self, price_id: str) -> Any:
        return self._call_with_retry(
            lambda: self._client.v1.prices.retrieve(price_id)
        )

    def retrieve_customer(self, customer_id: str) -> Any:
        return self._call_with_retry(
            lambda: self._client.v1.customers.retrieve(customer_id)
        )

    def create_meter_event(
        self,
        *,
        event_name: str,
        stripe_customer_id: str,
        identifier: str,
        value: int = 1,
        timestamp: int | None = None,
    ) -> Any:
        params: dict[str, Any] = {
            "event_name": event_name,
            "identifier": identifier,
            "payload": {
                "stripe_customer_id": stripe_customer_id,
                "value": str(value),
            },
        }
        if timestamp is not None:
            params["timestamp"] = timestamp

        return self._call_with_retry(
            lambda: self._client.v1.billing.meter_events.create(
                params=params,
                options={"idempotency_key": f"bp-meter-{identifier}"},
            )
        )

    def retrieve_upcoming_invoice_preview(
        self,
        *,
        customer_id: str,
        subscription_id: str,
    ) -> Any:
        return self._call_with_retry(
            lambda: self._client.v1.invoices.create_preview(
                params={
                    "customer": customer_id,
                    "subscription": subscription_id,
                }
            )
        )

    def list_customer_invoices(
        self,
        *,
        customer_id: str,
        subscription_id: str | None = None,
        limit: int = 20,
    ) -> list[Any]:
        params: dict[str, Any] = {"customer": customer_id, "limit": limit}
        if subscription_id:
            params["subscription"] = subscription_id
        invoices = self._call_with_retry(
            lambda: self._client.v1.invoices.list(params=params)
        )
        return list(getattr(invoices, "data", []) or [])

    def finalize_invoice(self, invoice_id: str) -> Any:
        return self._call_with_retry(
            lambda: self._client.v1.invoices.finalize_invoice(
                invoice_id,
                options={"idempotency_key": f"bp-finalize-{invoice_id}"},
            )
        )

    @staticmethod
    def verify_webhook_event(
        *,
        payload: bytes,
        sig_header: str,
        webhook_secret: str,
        tolerance_seconds: int = 300,
    ) -> Any:
        return stripe.Webhook.construct_event(
            payload=payload,
            sig_header=sig_header,
            secret=webhook_secret,
            tolerance=tolerance_seconds,
        )
