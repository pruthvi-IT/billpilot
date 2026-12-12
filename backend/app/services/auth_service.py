from fastapi import HTTPException, status

from app.core.config import settings
from app.core.security import (
    AuthConfigError,
    create_access_token,
    verify_password,
)
from app.schemas.auth import LoginRequest, TokenResponse, UserProfileResponse


def authenticate_demo_user(payload: LoginRequest) -> TokenResponse:
    """Validate demo account credentials and issue a signed JWT access token."""
    configured_email = (settings.demo_account_email or "").strip().lower()
    configured_hash = (settings.demo_account_password_hash or "").strip()

    if not configured_email or not configured_hash:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Demo authentication is not configured.",
        )

    submitted_email = payload.email.strip().lower()
    email_matches = submitted_email == configured_email
    password_matches = verify_password(payload.password, configured_hash)

    if not (email_matches and password_matches):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    try:
        token, expires_in = create_access_token(subject=configured_email)
    except AuthConfigError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(exc),
        ) from exc

    return TokenResponse(
        access_token=token,
        token_type="bearer",
        expires_in=expires_in,
    )


def get_demo_user_profile(email: str) -> UserProfileResponse:
    """Return profile metadata for the authenticated demo workspace user."""
    return UserProfileResponse(
        email=email,
        name="CloudDesk Engineering",
        workspace="CloudDesk",
        account_type="demo",
    )
