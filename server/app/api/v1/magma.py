"""Endpoint proksi status kebencanaan MAGMA Indonesia (PVMBG)."""

from fastapi import APIRouter, Depends, Query, status

from app.api.deps import get_magma_client
from app.core.errors import AppError
from app.schemas.magma import MagmaStatusListResponse
from app.services.magma_client import MagmaClient
from app.services.rate_limiter import RateLimitExceededError

router = APIRouter(prefix="/magma", tags=["MAGMA"])


@router.get("/status", response_model=MagmaStatusListResponse, operation_id="getMagmaStatus")
async def get_magma_status(
    hazard_type: str | None = Query(default=None, alias="type"),
    region: str | None = Query(default=None),
    magma_client: MagmaClient = Depends(get_magma_client),
) -> MagmaStatusListResponse:
    """Mengembalikan item status MAGMA secara verbatim sesuai MAGMA_MODE."""
    try:
        return await magma_client.fetch_status(hazard_type=hazard_type, region=region)
    except NotImplementedError as exc:
        raise AppError(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            code="MAGMA_REAL_NOT_IMPLEMENTED",
            message=str(exc),
        ) from exc
    except RateLimitExceededError as exc:
        raise AppError(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            code="MAGMA_RATE_LIMITED",
            message=str(exc),
        ) from exc
