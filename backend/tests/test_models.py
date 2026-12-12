from sqlalchemy import BigInteger, inspect

from app.db.base import Base
import app.models  # noqa: F401
from app.models import (
    Project,
    TestExecution,
    TestResult,
    TestScenario,
    TestSuite,
    UsageEvent,
)
from app.models.usage_event import BILLPILOT_METER_EVENT_NAME


def test_all_expected_tables_registered() -> None:
    """Verify all six domain tables are registered in Base.metadata."""
    expected_tables = {
        "projects",
        "test_suites",
        "test_scenarios",
        "test_executions",
        "test_results",
        "usage_events",
    }
    assert expected_tables.issubset(set(Base.metadata.tables.keys()))


def test_financial_columns_use_integer_minor_units() -> None:
    """Verify monetary amount columns use BigInteger and never floating point."""
    table = Base.metadata.tables["test_results"]
    for col_name in (
        "expected_amount_minor",
        "actual_amount_minor",
        "difference_amount_minor",
    ):
        assert isinstance(table.c[col_name].type, BigInteger)


def test_unique_and_check_constraints_present() -> None:
    """Verify key unique and check constraints are defined on tables."""
    test_results_constraints = {
        c.name for c in Base.metadata.tables["test_results"].constraints if c.name
    }
    assert "uq_test_results_execution_scenario_assertion" in test_results_constraints
    assert "ck_test_results_status" in test_results_constraints

    test_suites_constraints = {
        c.name for c in Base.metadata.tables["test_suites"].constraints if c.name
    }
    assert "ck_test_suites_status" in test_suites_constraints

    test_scenarios_constraints = {
        c.name for c in Base.metadata.tables["test_scenarios"].constraints if c.name
    }
    assert "ck_test_scenarios_scenario_type" in test_scenarios_constraints

    test_executions_constraints = {
        c.name for c in Base.metadata.tables["test_executions"].constraints if c.name
    }
    assert "ck_test_executions_status" in test_executions_constraints

    usage_events_constraints = {
        c.name for c in Base.metadata.tables["usage_events"].constraints if c.name
    }
    assert "ck_usage_events_status" in usage_events_constraints


def test_usage_event_defaults_and_meter_name() -> None:
    """Verify UsageEvent preserves the required Stripe meter event name and defaults."""
    assert BILLPILOT_METER_EVENT_NAME == "billingcrash_completed_test_suites"

    table = Base.metadata.tables["usage_events"]
    assert table.c["meter_event_name"].default.arg == "billingcrash_completed_test_suites"
    assert table.c["unit_price_minor"].default.arg == 200
    assert table.c["quantity"].default.arg == 1
    assert table.c["currency"].default.arg == "USD"
    assert table.c["status"].default.arg == "pending"
    assert table.c["retry_count"].default.arg == 0


def test_duplicate_usage_protection_constraints() -> None:
    """Verify unique constraints/indexes prevent duplicate billing per execution."""
    usage_table = Base.metadata.tables["usage_events"]
    unique_indexes = {
        tuple(idx.columns.keys())
        for idx in usage_table.indexes
        if idx.unique
    }
    unique_constraints = {
        tuple(c.columns.keys())
        for c in usage_table.constraints
        if hasattr(c, "columns") and getattr(c, "__class__", None).__name__ == "UniqueConstraint"
    }
    assert ("execution_id",) in unique_indexes or ("execution_id",) in unique_constraints
    assert ("stripe_event_identifier",) in unique_constraints or (
        "stripe_event_identifier",
    ) in unique_indexes


def test_model_relationships_configured() -> None:
    """Verify SQLAlchemy relationships are mapped across all models."""
    assert "test_suites" in inspect(Project).relationships
    assert {"project", "scenarios", "executions"}.issubset(
        set(inspect(TestSuite).relationships.keys())
    )
    assert {"test_suite", "results"}.issubset(
        set(inspect(TestScenario).relationships.keys())
    )
    assert {"test_suite", "results", "usage_event"}.issubset(
        set(inspect(TestExecution).relationships.keys())
    )
    assert {"execution", "scenario"}.issubset(
        set(inspect(TestResult).relationships.keys())
    )
    assert "execution" in inspect(UsageEvent).relationships
