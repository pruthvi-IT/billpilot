from typing import Any

from pydantic import BaseModel


class ErrorResponse(BaseModel):
    """Standardized API error response payload."""

    detail: Any
    request_id: str | None = None
