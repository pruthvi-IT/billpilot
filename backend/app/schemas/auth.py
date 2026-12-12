from pydantic import BaseModel, ConfigDict, Field


class LoginRequest(BaseModel):
    """Login credentials for the demonstration workspace account."""

    model_config = ConfigDict(extra="forbid")

    email: str = Field(min_length=3, max_length=255)
    password: str = Field(min_length=1, max_length=255)


class TokenResponse(BaseModel):
    """Bearer JWT access token response."""

    access_token: str
    token_type: str = "bearer"
    expires_in: int


class UserProfileResponse(BaseModel):
    """Authenticated workspace profile returned by GET /api/v1/auth/me."""

    email: str
    name: str
    workspace: str
    account_type: str
