"""Entrypoint FastAPI untuk server SIGAP-Posko."""

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.v1.router import api_v1_router
from app.core.config import Settings, get_settings
from app.core.errors import register_exception_handlers


def create_app(settings: Settings | None = None) -> FastAPI:
    """Factory aplikasi FastAPI dengan CORS berbasis env dan error handler seragam."""
    cfg = settings or get_settings()
    app = FastAPI(
        title="SIGAP-Posko API",
        version=cfg.app_version,
        summary="Kerangka backend kesiapsiagaan bencana geologi berbasis data MAGMA (PVMBG).",
        docs_url="/docs",
        redoc_url="/redoc",
        openapi_url="/openapi.json",
    )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=cfg.cors_origin_list,
        allow_credentials=True,
        allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "Accept"],
    )

    register_exception_handlers(app)
    app.include_router(api_v1_router)
    if settings is not None:
        app.dependency_overrides[get_settings] = lambda: settings
    return app


app = create_app()
