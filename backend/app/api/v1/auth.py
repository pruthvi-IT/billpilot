from fastapi import APIRouter, Depends, status

from app.api.dependencies import get_current_user, rate_limit_login
from app.schemas.auth import LoginRequest, TokenResponse, UserProfileResponse
from app.services import auth_service

router = APIRouter(prefix="/auth", tags=["Authentication"])


@router.post(
    "/login",
    response_model=TokenResponse,
    status_code=status.HTTP_200_OK,
    dependencies=[Depends(rate_limit_login)],
)
def login(payload: LoginRequest) -> TokenResponse:
    """Authenticate with the demo workspace account and issue a JWT access token."""
    return auth_service.authenticate_demo_user(payload)


@router.get(
    "/me",
    response_model=UserProfileResponse,
    status_code=status.HTTP_200_OK,
)
def get_me(
    current_user: UserProfileResponse = Depends(get_current_user),
) -> UserProfileResponse:
    """Return the authenticated demo workspace profile."""
    return current_user
