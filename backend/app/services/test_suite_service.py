from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.test_suite import TestSuite
from app.schemas.test_suite import TestSuiteCreate, TestSuiteUpdate
from app.services.project_service import get_project


def _validate_policy_length(billing_policy: str) -> None:
    if len(billing_policy) > settings.max_billing_policy_length:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail=(
                f"billing_policy exceeds maximum length of "
                f"{settings.max_billing_policy_length} characters."
            ),
        )


def create_test_suite(
    db: Session,
    project_id: UUID,
    payload: TestSuiteCreate,
) -> TestSuite:
    """Create a new draft test suite under an existing project."""
    get_project(db, project_id)
    _validate_policy_length(payload.billing_policy)

    suite = TestSuite(
        project_id=project_id,
        name=payload.name,
        billing_policy=payload.billing_policy,
        proposed_configuration=payload.proposed_configuration.model_dump(),
        status="draft",
    )
    db.add(suite)
    try:
        db.commit()
        db.refresh(suite)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to create test suite.",
        ) from exc
    return suite


def list_test_suites(
    db: Session,
    project_id: UUID,
    limit: int,
    offset: int,
) -> tuple[list[TestSuite], int]:
    """Return a paginated list of test suites for a project."""
    get_project(db, project_id)

    total = (
        db.scalar(
            select(func.count())
            .select_from(TestSuite)
            .where(TestSuite.project_id == project_id)
        )
        or 0
    )
    items = list(
        db.scalars(
            select(TestSuite)
            .where(TestSuite.project_id == project_id)
            .order_by(TestSuite.created_at.desc())
            .limit(limit)
            .offset(offset)
        ).all()
    )
    return items, total


def get_test_suite(db: Session, suite_id: UUID) -> TestSuite:
    """Retrieve a test suite by ID or raise HTTP 404."""
    suite = db.get(TestSuite, suite_id)
    if suite is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Test suite not found.",
        )
    return suite


EDITABLE_SUITE_STATUSES = {"draft", "needs_clarification", "failed"}


def update_test_suite(
    db: Session,
    suite_id: UUID,
    payload: TestSuiteUpdate,
) -> TestSuite:
    """Update a test suite in draft, needs_clarification, or failed status."""
    suite = get_test_suite(db, suite_id)

    if suite.status not in EDITABLE_SUITE_STATUSES:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Test suite can only be edited in draft, needs_clarification, or failed status.",
        )

    updates = payload.model_dump(exclude_unset=True)
    for required_field in ("name", "billing_policy", "proposed_configuration"):
        if required_field in updates and updates[required_field] is None:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
                detail=f"{required_field} must not be null.",
            )

    if "billing_policy" in updates:
        _validate_policy_length(updates["billing_policy"])

    policy_changed = (
        "billing_policy" in updates
        and updates["billing_policy"] != suite.billing_policy
    )

    for field, value in updates.items():
        setattr(suite, field, value)

    if suite.status != "draft" or policy_changed:
        suite.status = "draft"
        suite.extracted_rules = None
        suite.clarification_questions = None

    try:
        db.commit()
        db.refresh(suite)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to update test suite.",
        ) from exc
    return suite
