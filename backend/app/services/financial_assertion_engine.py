from dataclasses import dataclass
from decimal import Decimal
from typing import Any

FINALIZED_INVOICE_STATUSES = frozenset({"paid", "open"})


@dataclass(frozen=True)
class ExpectedAssertionInput:
    """Immutable expected financial assertion extracted from execution snapshot."""

    scenario_id: str
    scenario_type: str
    scenario_name: str
    assertion_key: str
    expected_amount_minor: int | None
    currency: str


@dataclass(frozen=True)
class InvoiceEvidenceInput:
    """Immutable Stripe invoice evidence for a single lifecycle period."""

    invoice_id: str | None
    status: str | None
    total_minor: int | None
    amount_due_minor: int | None
    amount_paid_minor: int | None
    currency: str | None
    livemode: bool
    customer_id: str | None = None
    subscription_id: str | None = None
    billing_reason: str | None = None


@dataclass(frozen=True)
class AssertionEvaluation:
    """Deterministic financial evaluation result for one scenario assertion."""

    scenario_id: str
    scenario_type: str
    assertion_key: str
    expected_amount_minor: int | None
    actual_amount_minor: int | None
    difference_amount_minor: int | None
    currency: str
    status: str
    discrepancy_type: str | None
    stripe_invoice_id: str | None
    explanation: str
    supporting_evidence: dict[str, Any]


def format_minor_usd(amount_minor: int) -> str:
    """Format integer minor units as a USD dollar string without floats."""
    dollars = Decimal(abs(amount_minor)) / Decimal(100)
    prefix = "-" if amount_minor < 0 else ""
    return f"{prefix}${dollars:.2f}"


def _scenario_label(scenario_type: str) -> str:
    labels = {
        "free_trial": "free trial invoice",
        "first_paid_invoice": "first paid invoice",
        "subscription_renewal": "subscription renewal invoice",
    }
    return labels.get(scenario_type, scenario_type.replace("_", " "))


def evaluate_assertion(
    expected: ExpectedAssertionInput,
    period_invoices: list[InvoiceEvidenceInput],
    *,
    expected_customer_id: str,
    expected_subscription_id: str,
    simulation_livemode: bool,
) -> AssertionEvaluation:
    """Compare one expected assertion against Stripe invoice evidence for its period."""
    label = _scenario_label(expected.scenario_type)

    if expected.expected_amount_minor is None:
        return AssertionEvaluation(
            scenario_id=expected.scenario_id,
            scenario_type=expected.scenario_type,
            assertion_key=expected.assertion_key,
            expected_amount_minor=None,
            actual_amount_minor=None,
            difference_amount_minor=None,
            currency=expected.currency.upper(),
            status="error",
            discrepancy_type=None,
            stripe_invoice_id=None,
            explanation=(
                f"The {label} could not be verified because the expected amount "
                "was missing from the execution snapshot."
            ),
            supporting_evidence={"reason": "missing_expected_amount"},
        )

    if simulation_livemode:
        return AssertionEvaluation(
            scenario_id=expected.scenario_id,
            scenario_type=expected.scenario_type,
            assertion_key=expected.assertion_key,
            expected_amount_minor=expected.expected_amount_minor,
            actual_amount_minor=None,
            difference_amount_minor=None,
            currency=expected.currency.upper(),
            status="error",
            discrepancy_type=None,
            stripe_invoice_id=None,
            explanation=(
                f"The {label} could not be verified because simulation evidence "
                "was not collected from a test-mode sandbox."
            ),
            supporting_evidence={"reason": "livemode_not_allowed"},
        )

    if len(period_invoices) == 0:
        return AssertionEvaluation(
            scenario_id=expected.scenario_id,
            scenario_type=expected.scenario_type,
            assertion_key=expected.assertion_key,
            expected_amount_minor=expected.expected_amount_minor,
            actual_amount_minor=None,
            difference_amount_minor=None,
            currency=expected.currency.upper(),
            status="error",
            discrepancy_type=None,
            stripe_invoice_id=None,
            explanation=(
                f"The {label} could not be verified because finalized Stripe "
                "invoice evidence was unavailable."
            ),
            supporting_evidence={"reason": "missing_invoice_evidence"},
        )

    if len(period_invoices) > 1:
        return AssertionEvaluation(
            scenario_id=expected.scenario_id,
            scenario_type=expected.scenario_type,
            assertion_key=expected.assertion_key,
            expected_amount_minor=expected.expected_amount_minor,
            actual_amount_minor=None,
            difference_amount_minor=None,
            currency=expected.currency.upper(),
            status="error",
            discrepancy_type=None,
            stripe_invoice_id=None,
            explanation=(
                f"The {label} could not be verified because multiple ambiguous "
                "Stripe invoices were found for the same billing period."
            ),
            supporting_evidence={
                "reason": "ambiguous_multiple_invoices",
                "invoice_ids": [inv.invoice_id for inv in period_invoices],
            },
        )

    invoice = period_invoices[0]

    validation_error = _validate_single_invoice(
        invoice=invoice,
        expected_currency=expected.currency,
        expected_customer_id=expected_customer_id,
        expected_subscription_id=expected_subscription_id,
    )
    if validation_error is not None:
        return AssertionEvaluation(
            scenario_id=expected.scenario_id,
            scenario_type=expected.scenario_type,
            assertion_key=expected.assertion_key,
            expected_amount_minor=expected.expected_amount_minor,
            actual_amount_minor=None,
            difference_amount_minor=None,
            currency=expected.currency.upper(),
            status="error",
            discrepancy_type=None,
            stripe_invoice_id=invoice.invoice_id,
            explanation=(
                f"The {label} could not be verified because the Stripe invoice "
                f"evidence failed validation ({validation_error})."
            ),
            supporting_evidence={
                "reason": validation_error,
                "invoice_status": invoice.status,
                "invoice_currency": invoice.currency,
                "livemode": invoice.livemode,
            },
        )

    assert invoice.total_minor is not None
    actual_minor = invoice.total_minor
    expected_minor = expected.expected_amount_minor
    diff_minor = actual_minor - expected_minor

    evidence_payload = {
        "invoice_id": invoice.invoice_id,
        "invoice_status": invoice.status,
        "total_minor": invoice.total_minor,
        "amount_due_minor": invoice.amount_due_minor,
        "amount_paid_minor": invoice.amount_paid_minor,
        "currency": invoice.currency,
        "billing_reason": invoice.billing_reason,
        "livemode": invoice.livemode,
    }

    if diff_minor == 0:
        return AssertionEvaluation(
            scenario_id=expected.scenario_id,
            scenario_type=expected.scenario_type,
            assertion_key=expected.assertion_key,
            expected_amount_minor=expected_minor,
            actual_amount_minor=actual_minor,
            difference_amount_minor=0,
            currency=expected.currency.upper(),
            status="pass",
            discrepancy_type=None,
            stripe_invoice_id=invoice.invoice_id,
            explanation=(
                "The Stripe invoice total matches the approved expected amount "
                f"of {format_minor_usd(expected_minor)}."
            ),
            supporting_evidence=evidence_payload,
        )

    if diff_minor > 0:
        discrepancy_type = "overbilling"
        explanation = (
            f"The approved billing policy requires a {label} of "
            f"{format_minor_usd(expected_minor)}. Stripe generated an invoice of "
            f"{format_minor_usd(actual_minor)}. The invoice exceeds the expected "
            f"amount by {format_minor_usd(diff_minor)}."
        )
    else:
        discrepancy_type = "underbilling"
        explanation = (
            f"The approved billing policy requires a {label} of "
            f"{format_minor_usd(expected_minor)}. Stripe generated an invoice of "
            f"{format_minor_usd(actual_minor)}. The invoice is below the expected "
            f"amount by {format_minor_usd(abs(diff_minor))}."
        )

    evidence_payload["discrepancy_type"] = discrepancy_type
    return AssertionEvaluation(
        scenario_id=expected.scenario_id,
        scenario_type=expected.scenario_type,
        assertion_key=expected.assertion_key,
        expected_amount_minor=expected_minor,
        actual_amount_minor=actual_minor,
        difference_amount_minor=diff_minor,
        currency=expected.currency.upper(),
        status="fail",
        discrepancy_type=discrepancy_type,
        stripe_invoice_id=invoice.invoice_id,
        explanation=explanation,
        supporting_evidence=evidence_payload,
    )


def _validate_single_invoice(
    *,
    invoice: InvoiceEvidenceInput,
    expected_currency: str,
    expected_customer_id: str,
    expected_subscription_id: str,
) -> str | None:
    if not invoice.invoice_id:
        return "missing_invoice_id"
    if invoice.livemode:
        return "invoice_livemode_true"
    if invoice.customer_id and invoice.customer_id != expected_customer_id:
        return "customer_mismatch"
    if invoice.subscription_id and invoice.subscription_id != expected_subscription_id:
        return "subscription_mismatch"
    if invoice.status not in FINALIZED_INVOICE_STATUSES:
        return "invoice_not_finalized"
    if not invoice.currency or invoice.currency.upper() != expected_currency.upper():
        return "currency_mismatch"
    if invoice.total_minor is None:
        return "missing_monetary_total"
    return None


def summarize_evaluations(
    evaluations: list[AssertionEvaluation],
) -> tuple[str, str, int, int]:
    """Return (execution_status, financial_outcome, total_overbilling, total_underbilling)."""
    if not evaluations:
        return "failed", "inconclusive", 0, 0

    has_error_or_skipped = any(e.status in {"error", "skipped"} for e in evaluations)
    has_fail = any(e.status == "fail" for e in evaluations)

    seen_overbilling_invoices: set[str] = set()
    seen_underbilling_invoices: set[str] = set()
    total_overbilling = 0
    total_underbilling = 0

    for item in evaluations:
        if item.status != "fail" or item.difference_amount_minor is None:
            continue
        inv_key = item.stripe_invoice_id or f"{item.scenario_id}:{item.assertion_key}"
        if item.difference_amount_minor > 0:
            if inv_key not in seen_overbilling_invoices:
                seen_overbilling_invoices.add(inv_key)
                total_overbilling += item.difference_amount_minor
        elif item.difference_amount_minor < 0:
            if inv_key not in seen_underbilling_invoices:
                seen_underbilling_invoices.add(inv_key)
                total_underbilling += abs(item.difference_amount_minor)

    if has_error_or_skipped:
        return "failed", "inconclusive", total_overbilling, total_underbilling
    if has_fail:
        return "completed", "failed", total_overbilling, total_underbilling
    return "completed", "passed", total_overbilling, total_underbilling
