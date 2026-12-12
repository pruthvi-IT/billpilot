from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.models.project import Project
from app.schemas.project import ProjectCreate, ProjectUpdate


def create_project(db: Session, payload: ProjectCreate) -> Project:
    """Create and persist a new billing validation project."""
    project = Project(
        name=payload.name,
        description=payload.description,
    )
    db.add(project)
    try:
        db.commit()
        db.refresh(project)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to create project.",
        ) from exc
    return project


def list_projects(db: Session, limit: int, offset: int) -> tuple[list[Project], int]:
    """Return a paginated list of projects ordered by creation time descending."""
    total = db.scalar(select(func.count()).select_from(Project)) or 0
    items = list(
        db.scalars(
            select(Project)
            .order_by(Project.created_at.desc())
            .limit(limit)
            .offset(offset)
        ).all()
    )
    return items, total


def get_project(db: Session, project_id: UUID) -> Project:
    """Retrieve a project by ID or raise HTTP 404."""
    project = db.get(Project, project_id)
    if project is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Project not found.",
        )
    return project


def update_project(
    db: Session,
    project_id: UUID,
    payload: ProjectUpdate,
) -> Project:
    """Update project fields and persist changes."""
    project = get_project(db, project_id)
    updates = payload.model_dump(exclude_unset=True)

    if "name" in updates and updates["name"] is None:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="name must not be null.",
        )

    for field, value in updates.items():
        setattr(project, field, value)

    try:
        db.commit()
        db.refresh(project)
    except SQLAlchemyError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="Failed to update project.",
        ) from exc
    return project
