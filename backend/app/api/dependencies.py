from collections.abc import Generator

from fastapi import Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.core.security import AuthConfigError, TokenVerificationError, decode_access_token
from app.schemas.auth import UserProfileResponse
from app.services import auth_service, rate_limit_service

_bearer_scheme = HTTPBearer(auto_error=False)


def _client_key(request: Request) -> str:
    return request.client.host if request.client else "unknown"


def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer_scheme),
) -> UserProfileResponse:
    """Validate Bearer JWT and return the authenticated demo workspace profile."""
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication credentials were not provided.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    try:
        payload = decode_access_token(credentials.credentials)
    except AuthConfigError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc
    except TokenVerificationError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=str(exc),
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc

    return auth_service.get_demo_user_profile(str(payload["sub"]))


def rate_limit_login(request: Request) -> None:
    """Rate limit login attempts per client IP."""
    rate_limit_service.check_login_rate_limit(_client_key(request))


def rate_limit_ai(
    request: Request,
    current_user: UserProfileResponse = Depends(get_current_user),
) -> None:
    """Rate limit AI analysis and generation requests."""
    rate_limit_service.check_ai_rate_limit(current_user.email)


def execution_quota_guard(
    request: Request,
    current_user: UserProfileResponse = Depends(get_current_user),
) -> Generator[None, None, None]:
    """Enforce concurrent, hourly, and daily simulation execution limits."""
    rate_limit_service.acquire_execution_quota(current_user.email)
    try:
        yield
    finally:
        rate_limit_service.release_execution_quota(current_user.email)
