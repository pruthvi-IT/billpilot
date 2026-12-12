from collections.abc import Generator
from unittest.mock import MagicMock, patch

from fastapi.testclient import TestClient
from sqlalchemy.exc import OperationalError

from app.db.session import get_db
from app.main import app

client = TestClient(app)


def test_readiness_check_success() -> None:
    """Verify readiness returns HTTP 200 when SELECT 1 succeeds."""
    mock_session = MagicMock()

    def override_get_db() -> Generator[MagicMock, None, None]:
        yield mock_session

    app.dependency_overrides[get_db] = override_get_db
    try:
        response = client.get("/api/v1/ready")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert response.json() == {
        "status": "ready",
        "database": "connected",
    }
    mock_session.execute.assert_called_once()
    executed_clause = str(mock_session.execute.call_args.args[0])
    assert executed_clause == "SELECT 1"


def test_readiness_check_database_failure() -> None:
    """Verify readiness returns HTTP 503 with a safe payload on DB failure."""
    mock_session = MagicMock()
    mock_session.execute.side_effect = OperationalError(
        "SELECT 1",
        {},
        Exception("postgresql://secret_user:secret_pass@db.example.com/postgres"),
    )

    def override_get_db() -> Generator[MagicMock, None, None]:
        yield mock_session

    app.dependency_overrides[get_db] = override_get_db
    try:
        response = client.get("/api/v1/ready")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 503
    assert response.json() == {
        "status": "unavailable",
        "database": "disconnected",
    }
    assert "secret_pass" not in response.text
    assert "secret_user" not in response.text


def test_readiness_check_unconfigured_database() -> None:
    """Verify readiness returns HTTP 503 when DATABASE_URL is not configured."""
    with patch("app.db.session.get_session_factory", return_value=None):
        response = client.get("/api/v1/ready")

    assert response.status_code == 503
    assert "detail" in response.json()


def test_health_independent_of_database() -> None:
    """Verify liveness remains HTTP 200 even when database is unconfigured."""
    with patch("app.db.session.get_session_factory", return_value=None):
        response = client.get("/api/v1/health")

    assert response.status_code == 200
    assert response.json() == {
        "status": "ok",
        "service": "billpilot-api",
        "version": "0.1.0",
    }
