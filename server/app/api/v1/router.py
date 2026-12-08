"""Agregasi seluruh router API v1 di bawah prefiks /api/v1."""

from fastapi import APIRouter

from app.api.v1 import admin, auth, checklists, health, magma, points, posko, route, validator

api_v1_router = APIRouter(prefix="/api/v1")
api_v1_router.include_router(health.router)
api_v1_router.include_router(auth.router)
api_v1_router.include_router(admin.router)
api_v1_router.include_router(magma.router)
api_v1_router.include_router(points.router)
api_v1_router.include_router(route.router)
api_v1_router.include_router(checklists.router)
api_v1_router.include_router(validator.router)
api_v1_router.include_router(posko.router)
