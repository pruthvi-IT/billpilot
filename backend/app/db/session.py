from collections.abc import Generator
from functools import lru_cache

from fastapi import HTTPException, status
from sqlalchemy import Engine, create_engine
from sqlalchemy.orm import Session, sessionmaker

from app.core.config import settings


@lru_cache
def get_engine() -> Engine | None:
    """Create and cache the SQLAlchemy engine if DATABASE_URL is configured."""
    database_url = settings.sqlalchemy_database_url
    if not database_url:
        return None

    return create_engine(
        database_url,
        pool_pre_ping=True,
        pool_size=5,
        max_overflow=10,
        pool_recycle=1800,
    )


@lru_cache
def get_session_factory() -> sessionmaker[Session] | None:
    """Create and cache the SQLAlchemy session factory."""
    engine = get_engine()
    if engine is None:
        return None

    return sessionmaker(
        bind=engine,
        autocommit=False,
        autoflush=False,
        expire_on_commit=False,
    )


def get_db() -> Generator[Session, None, None]:
    """Yield a database session and ensure it is closed after the request."""
    session_factory = get_session_factory()
    if session_factory is None:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Database is not configured or unavailable.",
        )

    db = session_factory()
    try:
        yield db
    finally:
        db.close()
