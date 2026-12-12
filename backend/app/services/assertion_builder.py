from decimal import Decimal, ROUND_HALF_UP

from app.schemas.billing_policy import ExtractedBillingRules
from app.schemas.test_scenario import (
    ExpectedAssertions,
    GeminiGeneratedScenario,
    ScenarioType,
)


class UnsupportedRuleError(ValueError):
    """Raised when extracted billing rules are incomplete or unsupported."""


def validate_rules_for_scenario_generation(rules: ExtractedBillingRules) -> None:
    """Ensure extracted rules are complete and within supported scope."""
    if rules.currency != "USD":
        raise UnsupportedRuleError("Only USD currency is supported.")
    if rules.billing_interval != "month":
        raise UnsupportedRuleError("Only monthly billing intervals are supported.")
    if rules.tax_enabled is not False:
        raise UnsupportedRuleError("Tax must be explicitly disabled (tax_enabled=false).")
    if rules.quantity != 1:
        raise UnsupportedRuleError("Only quantity=1 is supported.")
    if rules.recurring_price_minor is None or rules.recurring_price_minor <= 0:
        raise UnsupportedRuleError("recurring_price_minor must be a positive integer.")
    if rules.renewal_price_minor is None or rules.renewal_price_minor <= 0:
        raise UnsupportedRuleError("renewal_price_minor must be a positive integer.")

    discount_percent = rules.first_paid_month_discount_percent or 0
    discount_months = rules.discount_duration_months or 0
    if discount_months not in (0, 1):
        raise UnsupportedRuleError("Only 0 or 1 month discount duration is supported.")
    if discount_percent < 0 or discount_percent > 100:
        raise UnsupportedRuleError("Discount percentage must be between 0 and 100.")


def calculate_expected_amount_minor(
    rules: ExtractedBillingRules,
    scenario_type: ScenarioType,
) -> int:
    """Deterministically calculate expected invoice amount in integer minor units."""
    validate_rules_for_scenario_generation(rules)

    if scenario_type == "free_trial":
        return 0

    if scenario_type == "first_paid_invoice":
        assert rules.recurring_price_minor is not None
        discount_percent = rules.first_paid_month_discount_percent or 0
        discount_months = rules.discount_duration_months or 0
        if discount_percent > 0 and discount_months == 1:
            base = Decimal(rules.recurring_price_minor)
            discount = (base * Decimal(discount_percent) / Decimal(100)).quantize(
                Decimal("1"),
                rounding=ROUND_HALF_UP,
            )
            return rules.recurring_price_minor - int(discount)
        return rules.recurring_price_minor

    if scenario_type == "subscription_renewal":
        assert rules.renewal_price_minor is not None
        return rules.renewal_price_minor

    raise UnsupportedRuleError(f"Unsupported scenario_type: {scenario_type}")


def build_expected_assertions(
    rules: ExtractedBillingRules,
    scenario: GeminiGeneratedScenario,
) -> ExpectedAssertions:
    """Build validated deterministic expected assertions for a generated scenario."""
    expected_amount = calculate_expected_amount_minor(rules, scenario.scenario_type)
    assertion_keys: dict[ScenarioType, str] = {
        "free_trial": "free_trial_invoice_amount",
        "first_paid_invoice": "first_paid_invoice_amount",
        "subscription_renewal": "subscription_renewal_invoice_amount",
    }

    return ExpectedAssertions(
        assertion_key=assertion_keys[scenario.scenario_type],
        expected_amount_minor=expected_amount,
        currency="USD",
        descriptions=scenario.assertion_descriptions,
        business_rationale=scenario.business_rationale,
    )
