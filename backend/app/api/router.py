from fastapi import APIRouter

from app.api.v1 import auth, billing, dashboard, executions, projects, test_suites

api_router = APIRouter()
api_router.include_router(auth.router)
api_router.include_router(dashboard.router)
api_router.include_router(projects.router)
api_router.include_router(test_suites.router)
api_router.include_router(executions.router)
api_router.include_router(billing.router)
