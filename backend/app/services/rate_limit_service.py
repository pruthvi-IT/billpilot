from collections import defaultdict, deque
import threading
import time

from fastapi import HTTPException, status

from app.core.config import settings

_lock = threading.Lock()
_login_buckets: dict[str, deque[float]] = defaultdict(deque)
_ai_buckets: dict[str, deque[float]] = defaultdict(deque)
_exec_hour_buckets: dict[str, deque[float]] = defaultdict(deque)
_exec_day_buckets: dict[str, deque[float]] = defaultdict(deque)
_active_executions: dict[str, int] = defaultdict(int)


def reset_rate_limits() -> None:
    """Clear all in-memory rate limit buckets (used in tests)."""
    with _lock:
        _login_buckets.clear()
        _ai_buckets.clear()
        _exec_hour_buckets.clear()
        _exec_day_buckets.clear()
        _active_executions.clear()


def _check_sliding_window(
    buckets: dict[str, deque[float]],
    key: str,
    *,
    limit: int,
    window_seconds: int,
    detail: str,
) -> None:
    if not settings.rate_limit_enabled:
        return
    now = time.monotonic()
    cutoff = now - window_seconds
    with _lock:
        q = buckets[key]
        while q and q[0] <= cutoff:
            q.popleft()
        if len(q) >= limit:
            retry_after = max(1, int(window_seconds - (now - q[0])))
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail=detail,
                headers={"Retry-After": str(retry_after)},
            )
        q.append(now)


def check_login_rate_limit(client_key: str) -> None:
    """Enforce MAX_LOGIN_ATTEMPTS_PER_MINUTE."""
    _check_sliding_window(
        _login_buckets,
        client_key,
        limit=settings.max_login_attempts_per_minute,
        window_seconds=60,
        detail="Too many login attempts. Please try again later.",
    )


def check_ai_rate_limit(client_key: str) -> None:
    """Enforce MAX_AI_REQUESTS_PER_MINUTE."""
    _check_sliding_window(
        _ai_buckets,
        client_key,
        limit=settings.max_ai_requests_per_minute,
        window_seconds=60,
        detail="AI request rate limit exceeded. Please wait before retrying.",
    )


def acquire_execution_quota(client_key: str) -> None:
    """Enforce concurrent, hourly, and daily execution limits."""
    if not settings.rate_limit_enabled:
        return

    now = time.monotonic()
    with _lock:
        if _active_executions[client_key] >= settings.max_concurrent_executions:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Maximum concurrent execution limit reached.",
                headers={"Retry-After": "10"},
            )

        hour_q = _exec_hour_buckets[client_key]
        while hour_q and hour_q[0] <= now - 3600:
            hour_q.popleft()
        if len(hour_q) >= settings.max_executions_per_hour:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Hourly execution limit exceeded.",
                headers={"Retry-After": "60"},
            )

        day_q = _exec_day_buckets[client_key]
        while day_q and day_q[0] <= now - 86400:
            day_q.popleft()
        if len(day_q) >= settings.max_daily_executions:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Daily execution limit exceeded.",
                headers={"Retry-After": "300"},
            )

        _active_executions[client_key] += 1
        hour_q.append(now)
        day_q.append(now)


def release_execution_quota(client_key: str) -> None:
    """Decrement active execution count after simulation completes or fails."""
    with _lock:
        if _active_executions[client_key] > 0:
            _active_executions[client_key] -= 1
