"""Endpoint pemeriksaan kesehatan layanan."""

from datetime import UTC, datetime

from fastapi import APIRouter, Depends

from app.core.config import Settings, get_settings
from app.schemas.common import HealthResponse

router = APIRouter(tags=["Health"])


@router.get("/health", response_model=HealthResponse, operation_id="getHealth")
async def get_health(settings: Settings = Depends(get_settings)) -> HealthResponse:
    """Mengembalikan status kesehatan kerangka backend."""
    return HealthResponse(
        status="ok",
        service=settings.app_name,
        version=settings.app_version,
        magma_mode=settings.magma_mode,
        timestamp=datetime.now(UTC),
    )
