from collections.abc import Generator
from datetime import UTC, datetime, timedelta
from types import SimpleNamespace
from uuid import uuid4

from fastapi.testclient import TestClient
import pytest

from app.api.dependencies import get_current_user
from app.db.session import get_db
from app.main import app
from app.schemas.auth import UserProfileResponse
from app.services import dashboard_service


@pytest.fixture
def auth_client() -> Generator[TestClient, None, None]:
    app.dependency_overrides[get_current_user] = lambda: UserProfileResponse(
        email="engineering@example.com",
        name="CloudDesk Engineering",
        workspace="CloudDesk",
        account_type="demo",
    )
    with TestClient(app) as client:
        yield client
    app.dependency_overrides.clear()


def test_dashboard_summary_requires_authentication() -> None:
    app.dependency_overrides.clear()
    with TestClient(app) as client:
        response = client.get("/api/v1/dashboard/summary")
    assert response.status_code == 401


def test_dashboard_summary_empty_state(
    auth_client: TestClient,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    app.dependency_overrides[get_db] = lambda: SimpleNamespace()

    class EmptyResult:
        def all(self):
            return []

    class FakeDb:
        def scalar(self, stmt):
            return 0

        def execute(self, stmt):
            return EmptyResult()

        def scalars(self, stmt):
            return EmptyResult()

    app.dependency_overrides[get_db] = lambda: FakeDb()
    response = auth_client.get("/api/v1/dashboard/summary")
    assert response.status_code == 200
    body = response.json()
    assert body["total_projects"] == 0
    assert body["completed_test_suites"] == 0
    assert body["passed_financial_checks"] == 0
    assert body["failed_financial_checks"] == 0
    assert body["detected_overbilling_minor"] == 0
    assert body["detected_underbilling_minor"] == 0
    assert body["recent_simulations"] == []
    assert body["billing"]["reported_billable_suites"] == 0
    assert body["billing"]["unit_price_minor"] == 200
    assert body["billing"]["estimated_upcoming_charges_minor"] == 0


def test_dashboard_service_aggregates_and_deduplicates_discrepancies() -> None:
    now = datetime.now(UTC)
    project_id = uuid4()
    suite_id = uuid4()
    exec_completed_id = uuid4()
    exec_running_id = uuid4()

    exec_completed = SimpleNamespace(
        id=exec_completed_id,
        test_suite_id=suite_id,
        status="completed",
        created_at=now,
        started_at=now - timedelta(seconds=25),
        completed_at=now,
    )
    exec_running = SimpleNamespace(
        id=exec_running_id,
        test_suite_id=suite_id,
        status="running",
        created_at=now - timedelta(minutes=5),
        started_at=now - timedelta(minutes=5),
        completed_at=None,
    )

    results = [
        SimpleNamespace(
            id=uuid4(),
            execution_id=exec_completed_id,
            status="pass",
            difference_amount_minor=0,
            stripe_invoice_id="in_trial",
            assertion_key="free_trial_invoice_total",
        ),
        SimpleNamespace(
            id=uuid4(),
            execution_id=exec_completed_id,
            status="fail",
            difference_amount_minor=580,
            stripe_invoice_id="in_first_paid",
            assertion_key="first_paid_invoice_total",
        ),
        # Duplicate invoice discrepancy should not be double-counted
        SimpleNamespace(
            id=uuid4(),
            execution_id=exec_completed_id,
            status="fail",
            difference_amount_minor=580,
            stripe_invoice_id="in_first_paid",
            assertion_key="first_paid_invoice_total",
        ),
        SimpleNamespace(
            id=uuid4(),
            execution_id=exec_completed_id,
            status="fail",
            difference_amount_minor=-300,
            stripe_invoice_id="in_renewal",
            assertion_key="renewal_invoice_total",
        ),
        SimpleNamespace(
            id=uuid4(),
            execution_id=exec_running_id,
            status="error",
            difference_amount_minor=None,
            stripe_invoice_id=None,
            assertion_key="free_trial_invoice_total",
        ),
    ]

    usage_events = [
        SimpleNamespace(quantity=1, unit_price_minor=200, status="reported"),
    ]
    latest_invoice = SimpleNamespace(
        status="paid",
        amount_due_minor=200,
        amount_paid_minor=200,
        paid_at=now,
    )

    class ResultList:
        def __init__(self, rows):
            self._rows = rows

        def all(self):
            return self._rows

    class FakeDb:
        def __init__(self) -> None:
            self._scalar_calls = 0
            self._scalars_calls = 0

        def scalar(self, stmt):
            self._scalar_calls += 1
            if self._scalar_calls == 1:
                return 2
            return latest_invoice

        def execute(self, stmt):
            return ResultList(
                [
                    (exec_completed, "CloudDesk Suite", project_id, "CloudDesk SaaS"),
                    (exec_running, "CloudDesk Suite", project_id, "CloudDesk SaaS"),
                ]
            )

        def scalars(self, stmt):
            self._scalars_calls += 1
            if self._scalars_calls == 1:
                return ResultList(results)
            return ResultList(usage_events)

    summary = dashboard_service.get_dashboard_summary(FakeDb())  # type: ignore[arg-type]

    assert summary.total_projects == 2
    assert summary.completed_test_suites == 1
    assert summary.passed_financial_checks == 1
    assert summary.failed_financial_checks == 3
    assert summary.inconclusive_assertions == 1
    assert summary.total_evaluated_assertions == 5
    assert summary.inconclusive_executions == 1
    assert summary.detected_overbilling_minor == 580
    assert summary.detected_underbilling_minor == 300
    assert len(summary.recent_simulations) == 2

    first_sim = summary.recent_simulations[0]
    assert first_sim.execution_status == "completed"
    assert first_sim.financial_outcome == "failed"
    assert first_sim.duration_seconds == 25

    second_sim = summary.recent_simulations[1]
    assert second_sim.execution_status == "running"
    assert second_sim.financial_outcome == "inconclusive"
    assert second_sim.duration_seconds is None

    assert summary.billing.reported_billable_suites == 1
    assert summary.billing.unit_price_minor == 200
    assert summary.billing.estimated_upcoming_charges_minor == 200
    assert summary.billing.latest_invoice_status == "paid"
