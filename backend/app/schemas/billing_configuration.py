from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, StrictBool, StrictInt, model_validator


class BillingConfiguration(BaseModel):
    """Structured proposed Stripe billing configuration for initial lifecycle validation."""

    model_config = ConfigDict(extra="forbid")

    currency: Literal["USD"]
    recurring_price_minor: StrictInt = Field(gt=0)
    billing_interval: Literal["month"]
    trial_days: StrictInt = Field(ge=0, le=365)
    discount_enabled: StrictBool
    discount_percent: StrictInt = Field(ge=0, le=100)
    discount_duration_months: StrictInt = Field(ge=0, le=1)
    tax_enabled: Literal[False]
    quantity: StrictInt = Field(ge=1, le=1)

    @model_validator(mode="after")
    def validate_consistency(self) -> "BillingConfiguration":
        """Enforce cross-field consistency for discounts and literal types."""
        if isinstance(self.quantity, bool):
            raise ValueError("quantity must be an integer equal to 1.")

        if self.discount_enabled:
            if self.discount_percent <= 0:
                raise ValueError(
                    "discount_percent must be greater than 0 when discount_enabled is true."
                )
            if self.discount_duration_months != 1:
                raise ValueError(
                    "discount_duration_months must be 1 when discount_enabled is true."
                )
        else:
            if self.discount_percent != 0:
                raise ValueError(
                    "discount_percent must be 0 when discount_enabled is false."
                )
            if self.discount_duration_months != 0:
                raise ValueError(
                    "discount_duration_months must be 0 when discount_enabled is false."
                )

        return self
