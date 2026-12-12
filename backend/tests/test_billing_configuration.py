import pytest
from pydantic import ValidationError

from app.schemas.billing_configuration import BillingConfiguration


def _valid_config(**overrides: object) -> dict[str, object]:
    data: dict[str, object] = {
        "currency": "USD",
        "recurring_price_minor": 2900,
        "billing_interval": "month",
        "trial_days": 14,
        "discount_enabled": False,
        "discount_percent": 0,
        "discount_duration_months": 0,
        "tax_enabled": False,
        "quantity": 1,
    }
    data.update(overrides)
    return data


def test_valid_demonstration_configuration() -> None:
    """Verify the CloudDesk demonstration configuration validates cleanly."""
    config = BillingConfiguration(**_valid_config())
    assert config.currency == "USD"
    assert config.recurring_price_minor == 2900
    assert config.discount_enabled is False


def test_valid_enabled_discount_configuration() -> None:
    """Verify an enabled 1-month discount validates cleanly."""
    config = BillingConfiguration(
        **_valid_config(
            discount_enabled=True,
            discount_percent=20,
            discount_duration_months=1,
        )
    )
    assert config.discount_enabled is True
    assert config.discount_percent == 20
    assert config.discount_duration_months == 1


@pytest.mark.parametrize(
    "overrides",
    [
        {"currency": "EUR"},
        {"recurring_price_minor": 0},
        {"recurring_price_minor": -500},
        {"recurring_price_minor": 29.0},
        {"billing_interval": "year"},
        {"trial_days": -1},
        {"trial_days": 400},
        {"tax_enabled": True},
        {"quantity": 2},
        {"quantity": True},
        {"discount_enabled": False, "discount_percent": 20, "discount_duration_months": 0},
        {"discount_enabled": False, "discount_percent": 0, "discount_duration_months": 1},
        {"discount_enabled": True, "discount_percent": 0, "discount_duration_months": 1},
        {"discount_enabled": True, "discount_percent": 20, "discount_duration_months": 0},
        {"discount_enabled": True, "discount_percent": 20, "discount_duration_months": 2},
        {"unexpected_field": "nope"},
    ],
)
def test_invalid_billing_configurations_rejected(overrides: dict[str, object]) -> None:
    """Verify invalid currencies, floats, discounts, and unsupported fields fail."""
    with pytest.raises(ValidationError):
        BillingConfiguration(**_valid_config(**overrides))
