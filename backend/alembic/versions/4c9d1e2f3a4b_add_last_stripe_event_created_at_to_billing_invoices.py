"""add last_stripe_event_created_at to billing_invoices

Revision ID: 4c9d1e2f3a4b
Revises: 2aee28e9fd5f
Create Date: 2026-12-12 20:40:00.000000

"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = "4c9d1e2f3a4b"
down_revision: Union[str, Sequence[str], None] = "2aee28e9fd5f"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Add nullable last_stripe_event_created_at column for out-of-order webhook reconciliation."""
    op.add_column(
        "billing_invoices",
        sa.Column("last_stripe_event_created_at", sa.DateTime(timezone=True), nullable=True),
    )


def downgrade() -> None:
    """Remove last_stripe_event_created_at column."""
    op.drop_column("billing_invoices", "last_stripe_event_created_at")
