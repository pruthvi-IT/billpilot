from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Application settings loaded from environment variables and .env files."""

    app_name: str = "BillPilot API"
    app_version: str = "0.1.0"
    service_name: str = "billpilot-api"
    app_env: str = "development"
    environment: str = "development"
    debug: bool = False
    api_v1_prefix: str = "/api/v1"
    database_url: str | None = None

    gemini_api_key: str | None = None
    gemini_model: str = "gemini-3.1-flash-lite"
    gemini_timeout_seconds: float = 30.0

    stripe_secret_key: str | None = None
    stripe_simulation_timeout_seconds: float = 90.0
    stripe_poll_interval_seconds: float = 2.0
    stripe_max_retries: int = 3

    execution_worker_enabled: bool = True
    execution_worker_poll_interval_seconds: float = 2.0
    execution_job_lease_seconds: int = 120
    execution_job_heartbeat_seconds: float = 20.0
    execution_job_max_attempts: int = 3
    execution_job_retry_base_seconds: float = 5.0

    stripe_billing_meter_event_name: str = "billingcrash_completed_test_suites"
    stripe_billing_meter_id: str | None = None
    stripe_billing_price_id: str | None = None
    stripe_billing_customer_id: str | None = None
    stripe_billing_subscription_id: str | None = None
    billing_unit_price_minor: int = 200
    billing_currency: str = "USD"
    billing_usage_reporting_enabled: bool = False
    billing_max_retries: int = 3

    stripe_webhook_secret: str | None = None
    stripe_webhook_tolerance_seconds: int = 300
    billing_payment_collection_enabled: bool = False
    billing_demo_invoice_finalization_enabled: bool = False

    demo_account_email: str | None = None
    demo_account_password_hash: str | None = None
    jwt_secret_key: str | None = None
    jwt_algorithm: str = "HS256"
    jwt_access_token_expire_minutes: int = 60
    jwt_issuer: str = "billpilot-api"
    jwt_audience: str = "billpilot-client"

    cors_allowed_origins: list[str] = ["http://localhost:3000"]

    rate_limit_enabled: bool = True
    max_login_attempts_per_minute: int = 5
    max_ai_requests_per_minute: int = 5
    max_executions_per_hour: int = 5
    max_concurrent_executions: int = 1
    max_daily_executions: int = 20
    max_billing_policy_length: int = 10000
    max_request_body_bytes: int = 1048576

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    @property
    def sqlalchemy_database_url(self) -> str | None:
        """Return a SQLAlchemy-compatible PostgreSQL URL using the psycopg driver."""
        if not self.database_url:
            return None
        url = self.database_url.strip()
        if url.startswith("postgres://"):
            return "postgresql+psycopg://" + url[len("postgres://") :]
        if url.startswith("postgresql://"):
            return "postgresql+psycopg://" + url[len("postgresql://") :]
        return url


@lru_cache
def get_settings() -> Settings:
    """Return a cached instance of application settings."""
    return Settings()


settings = get_settings()
