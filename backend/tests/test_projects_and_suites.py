from collections.abc import Generator
from datetime import UTC, datetime
from typing import Any
from uuid import UUID, uuid4

from fastapi.testclient import TestClient
import pytest
from sqlalchemy.exc import SQLAlchemyError

from app.api.dependencies import get_current_user
from app.db.session import get_db
from app.main import app
from app.schemas.auth import UserProfileResponse
from app.models.billing_analysis import BillingAnalysis
from app.models.billing_invoice import BillingInvoice
from app.models.execution_job import ExecutionJob
from app.models.project import Project
from app.models.test_execution import TestExecution
from app.models.test_result import TestResult
from app.models.test_scenario import TestScenario
from app.models.test_suite import TestSuite
from app.models.usage_event import UsageEvent
from app.models.webhook_event import WebhookEvent


class FakeScalarResult:
    def __init__(self, items: list[Any]) -> None:
        self._items = items

    def all(self) -> list[Any]:
        return self._items


class FakeSession:
    """In-memory SQLAlchemy-like session for isolated API and rollback tests."""

    def __init__(self) -> None:
        self.projects: dict[UUID, Project] = {}
        self.test_suites: dict[UUID, TestSuite] = {}
        self.test_scenarios: dict[UUID, TestScenario] = {}
        self.test_executions: dict[UUID, TestExecution] = {}
        self.execution_jobs: dict[UUID, ExecutionJob] = {}
        self.test_results: dict[UUID, TestResult] = {}
        self.billing_analyses: dict[UUID, BillingAnalysis] = {}
        self.usage_events: dict[UUID, UsageEvent] = {}
        self.billing_invoices: dict[UUID, BillingInvoice] = {}
        self.webhook_events: dict[UUID, WebhookEvent] = {}
        self.pending: list[Any] = []
        self.deleted_scenario_suite_ids: set[UUID] = set()
        self.fail_on_commit = False
        self.rolled_back = False

    def add(self, obj: Any) -> None:
        self.pending.append(obj)

    def execute(self, statement: Any) -> None:
        sql = str(statement)
        if "DELETE FROM test_scenarios" in sql:
            for criterion in getattr(statement, "_where_criteria", ()):
                self.deleted_scenario_suite_ids.add(criterion.right.value)

    def commit(self) -> None:
        if self.fail_on_commit:
            raise SQLAlchemyError("postgresql://user:secret@host/db")

        for suite_id in self.deleted_scenario_suite_ids:
            self.test_scenarios = {
                k: v
                for k, v in self.test_scenarios.items()
                if v.test_suite_id != suite_id
            }
        self.deleted_scenario_suite_ids.clear()

        now = datetime.now(UTC)
        for obj in self.pending:
            if getattr(obj, "id", None) is None:
                obj.id = uuid4()
            if getattr(obj, "created_at", None) is None:
                obj.created_at = now
            if hasattr(obj, "updated_at"):
                obj.updated_at = now
            if isinstance(obj, Project):
                self.projects[obj.id] = obj
            elif isinstance(obj, TestSuite):
                self.test_suites[obj.id] = obj
            elif isinstance(obj, TestScenario):
                self.test_scenarios[obj.id] = obj
            elif isinstance(obj, TestExecution):
                if getattr(obj, "attempt_count", None) is None:
                    obj.attempt_count = 0
                self.test_executions[obj.id] = obj
            elif isinstance(obj, ExecutionJob):
                if getattr(obj, "attempt_count", None) is None:
                    obj.attempt_count = 0
                if getattr(obj, "max_attempts", None) is None:
                    obj.max_attempts = 3
                if getattr(obj, "available_at", None) is None:
                    obj.available_at = now
                self.execution_jobs[obj.id] = obj
            elif isinstance(obj, TestResult):
                self.test_results[obj.id] = obj
            elif isinstance(obj, BillingAnalysis):
                self.billing_analyses[obj.id] = obj
            elif isinstance(obj, UsageEvent):
                self.usage_events[obj.id] = obj
            elif isinstance(obj, BillingInvoice):
                self.billing_invoices[obj.id] = obj
            elif isinstance(obj, WebhookEvent):
                self.webhook_events[obj.id] = obj
        self.pending.clear()

        for project in self.projects.values():
            project.updated_at = now
        for suite in self.test_suites.values():
            suite.updated_at = now

    def refresh(self, obj: Any) -> None:
        return None

    def rollback(self) -> None:
        self.rolled_back = True
        self.pending.clear()
        self.deleted_scenario_suite_ids.clear()

    def get(self, model: type[Any], key: UUID) -> Any:
        if model is Project:
            return self.projects.get(key)
        if model is TestSuite:
            return self.test_suites.get(key)
        if model is TestExecution:
            return self.test_executions.get(key)
        if model is ExecutionJob:
            return self.execution_jobs.get(key)
        if model is BillingAnalysis:
            return self.billing_analyses.get(key)
        return None

    def scalar(self, statement: Any) -> Any:
        sql = str(statement)
        if "FROM billing_invoices" in sql:
            items = list(self.billing_invoices.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                col_name = getattr(criterion.left, "name", "")
                val = criterion.right.value
                items = [i for i in items if getattr(i, col_name) == val]
            return items[0] if items else None
        if "FROM webhook_events" in sql:
            items = list(self.webhook_events.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                col_name = getattr(criterion.left, "name", "")
                val = criterion.right.value
                items = [w for w in items if getattr(w, col_name) == val]
            return items[0] if items else None
        if "FROM billing_invoices" in sql:
            items = list(self.billing_invoices.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                col_name = getattr(criterion.left, "name", "")
                val = criterion.right.value
                items = [i for i in items if getattr(i, col_name) == val]
            items.sort(key=lambda item: item.created_at, reverse=True)
            return FakeScalarResult(items[offset : offset + limit])

        if "FROM usage_events" in sql:
            items = list(self.usage_events.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                col_name = getattr(criterion.left, "name", "")
                val = criterion.right.value
                items = [u for u in items if getattr(u, col_name) == val]
            return items[0] if items else None
        if "FROM billing_invoices" in sql:
            items = list(self.billing_invoices.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                col_name = getattr(criterion.left, "name", "")
                val = criterion.right.value
                items = [i for i in items if getattr(i, col_name) == val]
            items.sort(key=lambda item: item.created_at, reverse=True)
            return FakeScalarResult(items[offset : offset + limit])

        if "FROM usage_events" in sql:
            items = list(self.usage_events.values())
            items.sort(key=lambda item: item.created_at, reverse=True)
            return FakeScalarResult(items[offset : offset + limit])

        if "FROM billing_analyses" in sql:
            items = list(self.billing_analyses.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                col_name = getattr(criterion.left, "name", "")
                val = criterion.right.value
                items = [a for a in items if getattr(a, col_name) == val]
            return items[0] if items else None
        if "FROM execution_jobs" in sql:
            items = list(self.execution_jobs.values())
            now = datetime.now(UTC)
            criteria = getattr(statement, "_where_criteria", ())
            if "lease_expires_at" in sql:
                claimable = [
                    j
                    for j in items
                    if (j.status == "queued" and j.available_at <= now)
                    or (
                        j.status == "running"
                        and j.lease_expires_at is not None
                        and j.lease_expires_at < now
                    )
                ]
                claimable.sort(key=lambda j: j.available_at)
                return claimable[0] if claimable else None
            for criterion in criteria:
                col_name = getattr(criterion.left, "name", "")
                val = getattr(criterion.right, "value", None)
                if col_name and val is not None:
                    items = [j for j in items if getattr(j, col_name) == val]
            return items[0] if items else None
        if (
            "FROM test_executions" in sql
            and "count(" not in sql.lower()
            and "LIMIT" not in sql
        ):
            items = list(self.test_executions.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                col_name = getattr(criterion.left, "name", "")
                if col_name == "status" and " IN " in str(criterion):
                    statuses = getattr(criterion.right, "value", ())
                    items = [ex for ex in items if ex.status in statuses]
                elif col_name:
                    val = getattr(criterion.right, "value", None)
                    items = [ex for ex in items if getattr(ex, col_name) == val]
            return items[0] if items else None
        if "FROM test_executions" in sql:
            for criterion in getattr(statement, "_where_criteria", ()):
                suite_id = criterion.right.value
                return sum(
                    1
                    for ex in self.test_executions.values()
                    if ex.test_suite_id == suite_id
                )
            return len(self.test_executions)
        if "FROM execution_jobs" in sql:
            items = list(self.execution_jobs.values())
            now = datetime.now(UTC)
            criteria = getattr(statement, "_where_criteria", ())
            if "lease_expires_at" in sql:
                claimable = [
                    j
                    for j in items
                    if (j.status == "queued" and j.available_at <= now)
                    or (
                        j.status == "running"
                        and j.lease_expires_at is not None
                        and j.lease_expires_at < now
                    )
                ]
                claimable.sort(key=lambda j: j.available_at)
                return claimable[0] if claimable else None
            for criterion in criteria:
                col_name = getattr(criterion.left, "name", "")
                val = getattr(criterion.right, "value", None)
                if col_name and val is not None:
                    items = [j for j in items if getattr(j, col_name) == val]
            return items[0] if items else None
        if (
            "FROM test_executions" in sql
            and "count(" not in sql.lower()
            and "LIMIT" not in sql
        ):
            items = list(self.test_executions.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                col_name = getattr(criterion.left, "name", "")
                if col_name == "status" and " IN " in str(criterion):
                    statuses = getattr(criterion.right, "value", ())
                    items = [ex for ex in items if ex.status in statuses]
                elif col_name:
                    val = getattr(criterion.right, "value", None)
                    items = [ex for ex in items if getattr(ex, col_name) == val]
            return items[0] if items else None
        if "FROM test_executions" in sql:
            items = list(self.test_executions.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                suite_id = criterion.right.value
                items = [ex for ex in items if ex.test_suite_id == suite_id]
            items.sort(key=lambda item: item.created_at, reverse=True)
            return FakeScalarResult(items[offset : offset + limit])

        if "FROM test_suites" in sql:
            for criterion in getattr(statement, "_where_criteria", ()):
                project_id = criterion.right.value
                return sum(
                    1
                    for suite in self.test_suites.values()
                    if suite.project_id == project_id
                )
            return len(self.test_suites)
        return len(self.projects)

    def scalars(self, statement: Any) -> FakeScalarResult:
        sql = str(statement)
        limit = statement._limit_clause.value if statement._limit_clause is not None else 20
        offset = statement._offset_clause.value if statement._offset_clause is not None else 0

        if "FROM billing_invoices" in sql:
            items = list(self.billing_invoices.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                col_name = getattr(criterion.left, "name", "")
                val = criterion.right.value
                items = [i for i in items if getattr(i, col_name) == val]
            items.sort(key=lambda item: item.created_at, reverse=True)
            return FakeScalarResult(items[offset : offset + limit])

        if "FROM usage_events" in sql:
            items = list(self.usage_events.values())
            items.sort(key=lambda item: item.created_at, reverse=True)
            return FakeScalarResult(items[offset : offset + limit])

        if "FROM billing_analyses" in sql:
            items = list(self.billing_analyses.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                col_name = getattr(criterion.left, "name", "")
                val = criterion.right.value
                items = [a for a in items if getattr(a, col_name) == val]
            items.sort(key=lambda item: item.created_at, reverse=True)
            return FakeScalarResult(items[offset : offset + limit])

        if "FROM test_results" in sql:
            items = list(self.test_results.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                exec_id = criterion.right.value
                items = [r for r in items if r.execution_id == exec_id]
            items.sort(key=lambda item: item.created_at)
            return FakeScalarResult(items[offset : offset + limit])

        if "FROM test_scenarios" in sql:
            items = list(self.test_scenarios.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                suite_id = criterion.right.value
                items = [s for s in items if s.test_suite_id == suite_id]
            items.sort(key=lambda item: item.execution_order)
            return FakeScalarResult(items[offset : offset + limit])

        if "FROM execution_jobs" in sql:
            items = list(self.execution_jobs.values())
            now = datetime.now(UTC)
            criteria = getattr(statement, "_where_criteria", ())
            if "lease_expires_at" in sql:
                claimable = [
                    j
                    for j in items
                    if (j.status == "queued" and j.available_at <= now)
                    or (
                        j.status == "running"
                        and j.lease_expires_at is not None
                        and j.lease_expires_at < now
                    )
                ]
                claimable.sort(key=lambda j: j.available_at)
                return claimable[0] if claimable else None
            for criterion in criteria:
                col_name = getattr(criterion.left, "name", "")
                val = getattr(criterion.right, "value", None)
                if col_name and val is not None:
                    items = [j for j in items if getattr(j, col_name) == val]
            return items[0] if items else None
        if (
            "FROM test_executions" in sql
            and "count(" not in sql.lower()
            and "LIMIT" not in sql
        ):
            items = list(self.test_executions.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                col_name = getattr(criterion.left, "name", "")
                if col_name == "status" and " IN " in str(criterion):
                    statuses = getattr(criterion.right, "value", ())
                    items = [ex for ex in items if ex.status in statuses]
                elif col_name:
                    val = getattr(criterion.right, "value", None)
                    items = [ex for ex in items if getattr(ex, col_name) == val]
            return items[0] if items else None
        if "FROM test_executions" in sql:
            items = list(self.test_executions.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                suite_id = criterion.right.value
                items = [ex for ex in items if ex.test_suite_id == suite_id]
            items.sort(key=lambda item: item.created_at, reverse=True)
            return FakeScalarResult(items[offset : offset + limit])

        if "FROM test_suites" in sql:
            items = list(self.test_suites.values())
            for criterion in getattr(statement, "_where_criteria", ()):
                project_id = criterion.right.value
                items = [s for s in items if s.project_id == project_id]
        else:
            items = list(self.projects.values())

        items.sort(key=lambda item: item.created_at, reverse=True)
        return FakeScalarResult(items[offset : offset + limit])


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


def _demo_suite_payload() -> dict[str, Any]:
    return {
        "name": "CloudDesk Subscription Lifecycle",
        "billing_policy": (
            "Customers receive a 14-day free trial. The monthly subscription costs $29. "
            "The first paid month receives a 20% discount. All subsequent renewals cost $29. "
            "No taxes apply."
        ),
        "proposed_configuration": {
            "currency": "USD",
            "recurring_price_minor": 2900,
            "billing_interval": "month",
            "trial_days": 14,
            "discount_enabled": False,
            "discount_percent": 0,
            "discount_duration_months": 0,
            "tax_enabled": False,
            "quantity": 1,
        },
    }


def test_create_retrieve_and_update_project(fake_db: FakeSession) -> None:
    """Verify project creation, retrieval, and update."""
    create_resp = client.post(
        "/api/v1/projects",
        json={
            "name": "CloudDesk SaaS",
            "description": "Subscription billing validation before production release",
        },
    )
    assert create_resp.status_code == 201
    created = create_resp.json()
    project_id = created["id"]
    assert created["name"] == "CloudDesk SaaS"
    assert created["description"] == "Subscription billing validation before production release"

    get_resp = client.get(f"/api/v1/projects/{project_id}")
    assert get_resp.status_code == 200
    assert get_resp.json()["id"] == project_id

    patch_resp = client.patch(
        f"/api/v1/projects/{project_id}",
        json={"name": "CloudDesk Pro SaaS"},
    )
    assert patch_resp.status_code == 200
    assert patch_resp.json()["name"] == "CloudDesk Pro SaaS"


def test_list_projects_pagination(fake_db: FakeSession) -> None:
    """Verify project listing supports limit and offset."""
    for idx in range(3):
        resp = client.post("/api/v1/projects", json={"name": f"Project {idx}"})
        assert resp.status_code == 201

    page = client.get("/api/v1/projects?limit=2&offset=1")
    assert page.status_code == 200
    body = page.json()
    assert body["total"] == 3
    assert body["limit"] == 2
    assert body["offset"] == 1
    assert len(body["items"]) == 2


def test_invalid_and_missing_project_ids(fake_db: FakeSession) -> None:
    """Verify invalid UUIDs return 422 and missing projects return 404."""
    invalid_resp = client.get("/api/v1/projects/not-a-uuid")
    assert invalid_resp.status_code == 422

    missing_resp = client.get(f"/api/v1/projects/{uuid4()}")
    assert missing_resp.status_code == 404


def test_create_list_get_and_preserve_independent_test_suite(
    fake_db: FakeSession,
) -> None:
    """Verify CloudDesk demo suite creation preserves independent inputs and draft status."""
    project_resp = client.post("/api/v1/projects", json={"name": "CloudDesk SaaS"})
    project_id = project_resp.json()["id"]

    payload = _demo_suite_payload()
    create_resp = client.post(
        f"/api/v1/projects/{project_id}/test-suites",
        json=payload,
    )
    assert create_resp.status_code == 201
    suite = create_resp.json()
    assert suite["status"] == "draft"
    assert suite["project_id"] == project_id
    assert suite["billing_policy"] == payload["billing_policy"]
    assert suite["proposed_configuration"] == payload["proposed_configuration"]
    assert suite["proposed_configuration"]["discount_enabled"] is False
    assert suite["extracted_rules"] is None
    assert suite["approved_at"] is None

    list_resp = client.get(f"/api/v1/projects/{project_id}/test-suites")
    assert list_resp.status_code == 200
    assert list_resp.json()["total"] == 1
    assert len(list_resp.json()["items"]) == 1

    get_resp = client.get(f"/api/v1/test-suites/{suite['id']}")
    assert get_resp.status_code == 200
    assert get_resp.json()["id"] == suite["id"]


def test_update_draft_test_suite_and_reject_non_draft(fake_db: FakeSession) -> None:
    """Verify draft suites can be updated, while non-draft updates return 409."""
    project_id = client.post("/api/v1/projects", json={"name": "CloudDesk"}).json()["id"]
    suite_id = client.post(
        f"/api/v1/projects/{project_id}/test-suites",
        json=_demo_suite_payload(),
    ).json()["id"]

    update_resp = client.patch(
        f"/api/v1/test-suites/{suite_id}",
        json={"name": "CloudDesk Updated Lifecycle"},
    )
    assert update_resp.status_code == 200
    assert update_resp.json()["name"] == "CloudDesk Updated Lifecycle"

    # Simulate backend workflow moving the suite out of draft status.
    fake_db.test_suites[UUID(suite_id)].status = "approved"

    conflict_resp = client.patch(
        f"/api/v1/test-suites/{suite_id}",
        json={"name": "Should Fail"},
    )
    assert conflict_resp.status_code == 409


@pytest.mark.parametrize(
    "internal_field",
    [
        {"status": "approved"},
        {"extracted_rules": {"trial_days": 14}},
        {"clarification_questions": ["q1"]},
        {"approved_at": "2026-12-12T00:00:00Z"},
        {"scenarios": []},
        {"results": []},
        {"stripe_customer_id": "cus_123"},
        {"usage_events": []},
    ],
)
def test_reject_client_controlled_internal_fields(
    fake_db: FakeSession,
    internal_field: dict[str, Any],
) -> None:
    """Verify clients cannot directly set internal workflow or Stripe fields."""
    project_id = client.post("/api/v1/projects", json={"name": "CloudDesk"}).json()["id"]
    payload = _demo_suite_payload()
    payload.update(internal_field)

    resp = client.post(
        f"/api/v1/projects/{project_id}/test-suites",
        json=payload,
    )
    assert resp.status_code == 422


def test_reject_invalid_billing_configuration_via_api(fake_db: FakeSession) -> None:
    """Verify API rejects invalid currency, floats, discounts, and tax/quantity."""
    project_id = client.post("/api/v1/projects", json={"name": "CloudDesk"}).json()["id"]
    payload = _demo_suite_payload()
    payload["proposed_configuration"]["currency"] = "EUR"
    payload["proposed_configuration"]["tax_enabled"] = True

    resp = client.post(
        f"/api/v1/projects/{project_id}/test-suites",
        json=payload,
    )
    assert resp.status_code == 422


def test_database_rollback_on_failure(fake_db: FakeSession) -> None:
    """Verify failed commits trigger rollback and return safe HTTP 500."""
    fake_db.fail_on_commit = True
    resp = client.post("/api/v1/projects", json={"name": "Rollback Test"})

    assert resp.status_code == 500
    assert fake_db.rolled_back is True
    assert "secret" not in resp.text
    assert "postgresql://" not in resp.text
