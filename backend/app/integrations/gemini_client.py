import time
from typing import Any, TypeVar

from google import genai
from google.genai import errors, types
from pydantic import BaseModel, ValidationError

from app.core.config import settings
from app.prompts.billing_policy_prompt import (
    BILLING_POLICY_SYSTEM_INSTRUCTION,
    build_billing_policy_prompt,
)
from app.prompts.billing_root_cause_prompt import (
    BILLING_ROOT_CAUSE_SYSTEM_INSTRUCTION,
    build_root_cause_analysis_prompt,
)
from app.prompts.scenario_generation_prompt import (
    SCENARIO_GENERATION_SYSTEM_INSTRUCTION,
    build_scenario_generation_prompt,
)
from app.schemas.billing_policy import BillingPolicyExtractionResult
from app.schemas.root_cause_analysis import GeminiRootCauseAnalysisOutput
from app.schemas.test_scenario import GeminiScenarioGenerationResult

SchemaT = TypeVar("SchemaT", bound=BaseModel)


class GeminiIntegrationError(Exception):
    """Base exception for Gemini integration failures."""


class GeminiConfigError(GeminiIntegrationError):
    """Raised when Gemini configuration is missing or invalid."""


class GeminiAuthError(GeminiIntegrationError):
    """Raised when Gemini rejects credentials."""


class GeminiModelError(GeminiIntegrationError):
    """Raised when the requested Gemini model or request is invalid/unavailable."""


class GeminiRateLimitError(GeminiIntegrationError):
    """Raised when Gemini rate limits requests."""


class GeminiTransientError(GeminiIntegrationError):
    """Raised on transient Gemini service/network/timeout errors."""


class GeminiResponseError(GeminiIntegrationError):
    """Raised when Gemini returns invalid or unparseable structured output."""


def _generate_structured_with_metrics(
    *,
    prompt: str,
    system_instruction: str,
    response_schema: type[SchemaT],
    api_key: str | None = None,
    model: str | None = None,
    timeout_seconds: float | None = None,
    max_retries: int = 2,
) -> tuple[SchemaT, int, int]:
    """Call Gemini and return (validated_output, response_time_ms, retry_count)."""
    resolved_key = (api_key if api_key is not None else settings.gemini_api_key) or ""
    if not resolved_key.strip():
        raise GeminiConfigError("GEMINI_API_KEY is not configured.")

    resolved_model = model or settings.gemini_model
    resolved_timeout = (
        timeout_seconds
        if timeout_seconds is not None
        else settings.gemini_timeout_seconds
    )

    client = genai.Client(
        api_key=resolved_key.strip(),
        http_options=types.HttpOptions(timeout=int(resolved_timeout * 1000)),
    )
    config = types.GenerateContentConfig(
        system_instruction=system_instruction,
        response_mime_type="application/json",
        response_schema=response_schema,
        temperature=0.0,
    )

    t0 = time.perf_counter()
    last_error: Exception | None = None
    for attempt in range(max_retries + 1):
        try:
            response = client.models.generate_content(
                model=resolved_model,
                contents=prompt,
                config=config,
            )
            raw_text = getattr(response, "text", None)
            if not raw_text:
                raise GeminiResponseError("Gemini returned an empty response.")
            parsed = response_schema.model_validate_json(raw_text)
            elapsed_ms = int((time.perf_counter() - t0) * 1000)
            return parsed, elapsed_ms, attempt
        except errors.APIError as exc:
            status_code = getattr(exc, "code", None)
            if status_code in (401, 403):
                raise GeminiAuthError("Gemini authentication failed.") from exc
            if status_code in (400, 404):
                raise GeminiModelError(
                    "Gemini model is unavailable or request was rejected."
                ) from exc
            if status_code == 429:
                last_error = GeminiRateLimitError("Gemini rate limit exceeded.")
            elif status_code in (500, 502, 503, 504):
                last_error = GeminiTransientError(
                    "Gemini service is temporarily unavailable."
                )
            else:
                raise GeminiModelError("Gemini API request failed.") from exc
        except (TimeoutError, ConnectionError, OSError) as exc:
            last_error = GeminiTransientError(
                "Gemini request timed out or failed to connect."
            )
            last_error.__cause__ = exc
        except (ValidationError, ValueError) as exc:
            raise GeminiResponseError(
                "Gemini returned invalid structured output."
            ) from exc

        if attempt < max_retries:
            time.sleep(0.5 * (2**attempt))

    if last_error is not None:
        raise last_error
    raise GeminiTransientError("Gemini request failed after retries.")


def _generate_structured(
    *,
    prompt: str,
    system_instruction: str,
    response_schema: type[SchemaT],
    api_key: str | None = None,
    model: str | None = None,
    timeout_seconds: float | None = None,
    max_retries: int = 2,
) -> SchemaT:
    """Call Gemini with structured output, bounded retries, and Pydantic validation."""
    parsed, _, _ = _generate_structured_with_metrics(
        prompt=prompt,
        system_instruction=system_instruction,
        response_schema=response_schema,
        api_key=api_key,
        model=model,
        timeout_seconds=timeout_seconds,
        max_retries=max_retries,
    )
    return parsed


def extract_billing_policy(
    billing_policy: str,
    *,
    api_key: str | None = None,
    model: str | None = None,
    timeout_seconds: float | None = None,
    max_retries: int = 2,
) -> BillingPolicyExtractionResult:
    """Call Gemini to extract structured billing rules from natural language."""
    return _generate_structured(
        prompt=build_billing_policy_prompt(billing_policy),
        system_instruction=BILLING_POLICY_SYSTEM_INSTRUCTION,
        response_schema=BillingPolicyExtractionResult,
        api_key=api_key,
        model=model,
        timeout_seconds=timeout_seconds,
        max_retries=max_retries,
    )


def generate_test_scenarios(
    extracted_rules: dict[str, Any],
    *,
    api_key: str | None = None,
    model: str | None = None,
    timeout_seconds: float | None = None,
    max_retries: int = 2,
) -> GeminiScenarioGenerationResult:
    """Call Gemini to generate structured test scenarios from extracted rules."""
    return _generate_structured(
        prompt=build_scenario_generation_prompt(extracted_rules),
        system_instruction=SCENARIO_GENERATION_SYSTEM_INSTRUCTION,
        response_schema=GeminiScenarioGenerationResult,
        api_key=api_key,
        model=model,
        timeout_seconds=timeout_seconds,
        max_retries=max_retries,
    )


def generate_root_cause_analysis(
    context: dict[str, Any],
    *,
    api_key: str | None = None,
    model: str | None = None,
    timeout_seconds: float | None = None,
    max_retries: int = 2,
) -> tuple[GeminiRootCauseAnalysisOutput, int, int]:
    """Call Gemini to analyze verified discrepancies and return (output, ms, retries)."""
    return _generate_structured_with_metrics(
        prompt=build_root_cause_analysis_prompt(context),
        system_instruction=BILLING_ROOT_CAUSE_SYSTEM_INSTRUCTION,
        response_schema=GeminiRootCauseAnalysisOutput,
        api_key=api_key,
        model=model,
        timeout_seconds=timeout_seconds,
        max_retries=max_retries,
    )
