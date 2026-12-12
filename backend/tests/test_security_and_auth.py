from collections.abc import Generator
from datetime import timedelta
from uuid import uuid4

from fastapi.testclient import TestClient
import jwt
import pytest

from app.core.config import settings
from app.core.security import (
    create_access_token,
    generate_jwt_secret,
    hash_password,
)
from app.db.session import get_db
from app.main import app
from tests.test_projects_and_suites import FakeSession, _demo_suite_payload


@pytest.fixture
def configured_auth(monkeypatch: pytest.MonkeyPatch) -> str:
    secret = generate_jwt_secret()
    password = "demo-secret-password-123!"
    monkeypatch.setattr(settings, "demo_account_email", "engineering@example.com")
    monkeypatch.setattr(settings, "demo_account_password_hash", hash_password(password))
    monkeypatch.setattr(settings, "jwt_secret_key", secret)
    monkeypatch.setattr(settings, "jwt_algorithm", "HS256")
    monkeypatch.setattr(settings, "jwt_access_token_expire_minutes", 60)
    return password


@pytest.fixture
def db_only() -> Generator[FakeSession, None, None]:
    session = FakeSession()

    def override_get_db() -> Generator[FakeSession, None, None]:
        yield session

    app.dependency_overrides[get_db] = override_get_db
    try:
        yield session
    finally:
        app.dependency_overrides.clear()


client = TestClient(app)


def test_login_and_me_and_invalid_tokens(configured_auth: str) -> None:
    """Verify login, /auth/me, and strict JWT validation."""
    bad = client.post(
        "/api/v1/auth/login",
        json={"email": "engineering@example.com", "password": "wrong"},
    )
    assert bad.status_code == 401

    ok = client.post(
        "/api/v1/auth/login",
        json={"email": "engineering@example.com", "password": configured_auth},
    )
    assert ok.status_code == 200
    token_data = ok.json()
    assert token_data["token_type"] == "bearer"
    assert token_data["expires_in"] == 3600
    token = token_data["access_token"]

    me = client.get(
        "/api/v1/auth/me",
        headers={"Authorization": f"Bearer {token}"},
    )
    assert me.status_code == 200
    assert me.json() == {
        "email": "engineering@example.com",
        "name": "CloudDesk Engineering",
        "workspace": "CloudDesk",
        "account_type": "demo",
    }

    # Expired token -> 401.
    expired_token, _ = create_access_token(
        subject="engineering@example.com",
        expires_delta=timedelta(minutes=-5),
    )
    assert (
        client.get(
            "/api/v1/auth/me",
            headers={"Authorization": f"Bearer {expired_token}"},
        ).status_code
        == 401
    )

    # Wrong algorithm -> 401.
    wrong_alg = jwt.encode(
        {
            "sub": "engineering@example.com",
            "iss": settings.jwt_issuer,
            "aud": settings.jwt_audience,
            "iat": 1,
            "exp": 9999999999,
        },
        settings.jwt_secret_key,
        algorithm="HS512",
    )
    assert (
        client.get(
            "/api/v1/auth/me",
            headers={"Authorization": f"Bearer {wrong_alg}"},
        ).status_code
        == 401
    )


@pytest.mark.parametrize(
    ("method", "path"),
    [
        ("GET", "/api/v1/auth/me"),
        ("GET", "/api/v1/projects"),
        ("POST", "/api/v1/projects"),
        ("GET", f"/api/v1/test-suites/{uuid4()}"),
        ("POST", f"/api/v1/test-suites/{uuid4()}/analyze"),
        ("POST", f"/api/v1/test-suites/{uuid4()}/executions"),
        ("GET", f"/api/v1/executions/{uuid4()}/report"),
        ("GET", "/api/v1/billing/validate"),
        ("GET", "/api/v1/billing/usage"),
        ("GET", "/api/v1/billing/invoices"),
    ],
)
def test_protected_endpoints_require_authentication(method: str, path: str) -> None:
    """Verify all protected endpoints reject unauthenticated requests with 401."""
    resp = client.request(method, path)
    assert resp.status_code == 401


def test_login_rate_limiting(
    configured_auth: str,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify login endpoint enforces MAX_LOGIN_ATTEMPTS_PER_MINUTE."""
    monkeypatch.setattr(settings, "rate_limit_enabled", True)
    monkeypatch.setattr(settings, "max_login_attempts_per_minute", 2)

    for _ in range(2):
        resp = client.post(
            "/api/v1/auth/login",
            json={"email": "engineering@example.com", "password": "wrong"},
        )
        assert resp.status_code == 401

    limited = client.post(
        "/api/v1/auth/login",
        json={"email": "engineering@example.com", "password": configured_auth},
    )
    assert limited.status_code == 429
    assert "Retry-After" in limited.headers


def test_ai_rate_limiting_and_execution_quota(
    configured_auth: str,
    db_only: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify AI rate limit and hourly execution quota return 429."""
    monkeypatch.setattr(settings, "rate_limit_enabled", True)
    monkeypatch.setattr(settings, "max_ai_requests_per_minute", 1)
    monkeypatch.setattr(settings, "max_executions_per_hour", 1)

    token, _ = create_access_token(subject="engineering@example.com")
    headers = {"Authorization": f"Bearer {token}"}

    # 1st AI call hits 404 (missing suite) after consuming 1 AI token; 2nd hits 429.
    assert (
        client.post(f"/api/v1/test-suites/{uuid4()}/analyze", headers=headers).status_code
        == 404
    )
    assert (
        client.post(f"/api/v1/test-suites/{uuid4()}/analyze", headers=headers).status_code
        == 429
    )

    # 1st execution call hits 404 (missing suite) after consuming quota; 2nd hits 429.
    assert (
        client.post(
            f"/api/v1/test-suites/{uuid4()}/executions", headers=headers
        ).status_code
        == 404
    )
    assert (
        client.post(
            f"/api/v1/test-suites/{uuid4()}/executions", headers=headers
        ).status_code
        == 429
    )


def test_request_body_limit_policy_length_cors_and_request_id(
    configured_auth: str,
    db_only: FakeSession,
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Verify 413 body limit, 422 policy length limit, CORS headers, and X-Request-ID."""
    monkeypatch.setattr(settings, "max_request_body_bytes", 100)
    oversized = client.post(
        "/api/v1/auth/login",
        json={"email": "engineering@example.com", "password": "x" * 200},
    )
    assert oversized.status_code == 413
    monkeypatch.setattr(settings, "max_request_body_bytes", 1048576)

    token, _ = create_access_token(subject="engineering@example.com")
    headers = {"Authorization": f"Bearer {token}", "Origin": "http://localhost:3000"}
    proj = client.post("/api/v1/projects", json={"name": "CorsCheck"}, headers=headers)
    assert proj.status_code == 201
    assert "X-Request-ID" in proj.headers
    assert proj.headers.get("access-control-allow-origin") == "http://localhost:3000"

    pid = proj.json()["id"]
    long_suite = _demo_suite_payload()
    long_suite["billing_policy"] = "A" * 10001
    too_long = client.post(
        f"/api/v1/projects/{pid}/test-suites",
        json=long_suite,
        headers=headers,
    )
    assert too_long.status_code == 422
