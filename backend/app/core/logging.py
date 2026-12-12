import logging


def configure_logging(level: int = logging.INFO) -> None:
    """Configure concise application logging without exposing secrets."""
    logging.basicConfig(
        level=level,
        format="%(asctime)s %(levelname)s [%(name)s] %(message)s",
    )
    # Keep third-party HTTP debug logs quiet so Authorization/API keys are never logged.
    logging.getLogger("httpx").setLevel(logging.WARNING)
    logging.getLogger("httpcore").setLevel(logging.WARNING)
