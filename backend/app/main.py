from contextlib import asynccontextmanager

from fastapi import Depends, FastAPI, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.api.router import api_router
from app.core.config import settings
from app.core.exceptions import register_exception_handlers
from app.core.logging import configure_logging
from app.db.session import get_db, get_session_factory
from app.middleware.request_id import RequestIDMiddleware
from app.middleware.request_limits import RequestSizeLimitMiddleware
from app.services.execution_worker_service import ExecutionWorker

configure_logging()


@asynccontextmanager
async def lifespan(app: FastAPI):
    worker: ExecutionWorker | None = None
    session_factory = get_session_factory()
    if settings.execution_worker_enabled and session_factory is not None:
        worker = ExecutionWorker(session_factory)
        worker.start()
    app.state.execution_worker = worker
    try:
        yield
    finally:
        if worker is not None:
            await worker.stop()


app = FastAPI(
    title=settings.app_name,
    version=settings.app_version,
    lifespan=lifespan,
)

app.add_middleware(RequestSizeLimitMiddleware)
app.add_middleware(RequestIDMiddleware)
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_allowed_origins,
    allow_credentials=True,
    allow_methods=["GET", "POST", "PATCH", "OPTIONS"],
    allow_headers=[
        "Authorization",
        "Content-Type",
        "X-Request-ID",
        "Stripe-Signature",
        "Idempotency-Key",
    ],
)

register_exception_handlers(app)


@app.get(f"{settings.api_v1_prefix}/health", tags=["Health"])
def health_check() -> dict[str, str]:
    """Return service liveness status independent of database availability."""
    return {
        "status": "ok",
        "service": settings.service_name,
        "version": settings.app_version,
    }


@app.get(f"{settings.api_v1_prefix}/ready", tags=["Health"])
def readiness_check(db: Session = Depends(get_db)) -> JSONResponse:
    """Verify PostgreSQL connectivity using SELECT 1."""
    try:
        db.execute(text("SELECT 1"))
    except SQLAlchemyError:
        return JSONResponse(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            content={
                "status": "unavailable",
                "database": "disconnected",
            },
        )

    return JSONResponse(
        status_code=status.HTTP_200_OK,
        content={
            "status": "ready",
            "database": "connected",
        },
    )


app.include_router(api_router, prefix=settings.api_v1_prefix)
