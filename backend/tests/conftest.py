from collections.abc import Generator

import pytest

from app.core.config import settings
from app.services.rate_limit_service import reset_rate_limits


@pytest.fixture(autouse=True)
def _reset_limits_between_tests(monkeypatch: pytest.MonkeyPatch) -> Generator[None, None, None]:
    reset_rate_limits()
    monkeypatch.setattr(settings, "rate_limit_enabled", False)
    yield
    reset_rate_limits()
