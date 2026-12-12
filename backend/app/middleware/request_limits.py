from fastapi import status
from fastapi.responses import JSONResponse
from starlette.middleware.base import BaseHTTPMiddleware, RequestResponseEndpoint
from starlette.requests import Request
from starlette.responses import Response

from app.core.config import settings


class RequestSizeLimitMiddleware(BaseHTTPMiddleware):
    """Reject oversized HTTP request bodies with HTTP 413."""

    async def dispatch(
        self, request: Request, call_next: RequestResponseEndpoint
    ) -> Response:
        max_bytes = settings.max_request_body_bytes
        content_length = request.headers.get("content-length")
        if content_length is not None:
            try:
                if int(content_length) > max_bytes:
                    return JSONResponse(
                        status_code=status.HTTP_413_CONTENT_TOO_LARGE,
                        content={
                            "detail": f"Request body exceeds maximum allowed size of {max_bytes} bytes.",
                            "request_id": getattr(request.state, "request_id", None),
                        },
                    )
            except ValueError:
                pass

        if request.method in {"POST", "PUT", "PATCH"}:
            body = await request.body()
            if len(body) > max_bytes:
                return JSONResponse(
                    status_code=status.HTTP_413_CONTENT_TOO_LARGE,
                    content={
                        "detail": f"Request body exceeds maximum allowed size of {max_bytes} bytes.",
                        "request_id": getattr(request.state, "request_id", None),
                    },
                )

        return await call_next(request)
