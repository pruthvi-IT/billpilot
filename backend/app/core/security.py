from datetime import UTC, datetime, timedelta
import getpass
import secrets
from typing import Any

import jwt
from jwt import InvalidTokenError
from pwdlib import PasswordHash

from app.core.config import settings

_password_hasher = PasswordHash.recommended()


class AuthConfigError(RuntimeError):
    """Raised when JWT or demo authentication configuration is missing."""


class TokenVerificationError(Exception):
    """Raised when a JWT access token is invalid, expired, or untrusted."""


def hash_password(plain_password: str) -> str:
    """Hash a plain-text password using Argon2."""
    return _password_hasher.hash(plain_password)


def verify_password(plain_password: str, password_hash: str) -> bool:
    """Verify a plain-text password against a stored Argon2 hash."""
    if not plain_password or not password_hash:
        return False
    try:
        return _password_hasher.verify(plain_password, password_hash)
    except Exception:
        return False


def generate_jwt_secret() -> str:
    """Generate a cryptographically secure random JWT signing secret."""
    return secrets.token_urlsafe(48)


def create_access_token(
    *,
    subject: str,
    expires_delta: timedelta | None = None,
) -> tuple[str, int]:
    """Create a signed JWT access token and return (token, expires_in_seconds)."""
    secret = (settings.jwt_secret_key or "").strip()
    if len(secret) < 16:
        raise AuthConfigError(
            "JWT_SECRET_KEY must be configured with at least 16 characters."
        )

    expire_minutes = settings.jwt_access_token_expire_minutes
    delta = expires_delta or timedelta(minutes=expire_minutes)
    now = datetime.now(UTC)
    exp = now + delta

    payload: dict[str, Any] = {
        "sub": subject,
        "iss": settings.jwt_issuer,
        "aud": settings.jwt_audience,
        "iat": int(now.timestamp()),
        "exp": int(exp.timestamp()),
    }
    token = jwt.encode(payload, secret, algorithm=settings.jwt_algorithm)
    return token, int(delta.total_seconds())


def decode_access_token(token: str) -> dict[str, Any]:
    """Decode and validate a JWT using strict algorithm, issuer, audience, and expiry checks."""
    secret = (settings.jwt_secret_key or "").strip()
    if len(secret) < 16:
        raise AuthConfigError("JWT_SECRET_KEY is not configured.")

    try:
        payload = jwt.decode(
            token,
            secret,
            algorithms=[settings.jwt_algorithm],
            issuer=settings.jwt_issuer,
            audience=settings.jwt_audience,
            options={"require": ["sub", "iss", "aud", "exp", "iat"]},
        )
    except InvalidTokenError as exc:
        raise TokenVerificationError("Invalid or expired access token.") from exc

    if not payload.get("sub"):
        raise TokenVerificationError("Token subject is missing.")
    return payload


if __name__ == "__main__":
    print("JWT_SECRET_KEY=" + generate_jwt_secret())
    pwd = getpass.getpass("Enter demo password to hash (input hidden): ")
    if pwd:
        print("DEMO_ACCOUNT_PASSWORD_HASH=" + hash_password(pwd))
