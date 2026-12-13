"""Endpoint proksi status kebencanaan & layer GeoServer MAGMA Indonesia (PVMBG)."""

from typing import Literal

from fastapi import APIRouter, Depends, Query, Response, status

from app.api.deps import get_magma_client
from app.core.errors import AppError
from app.schemas.magma import MagmaLayerListResponse, MagmaStatusListResponse
from app.services.magma_client import (
    InvalidMagmaLayerError,
    MagmaClient,
    MagmaUpstreamError,
)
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
    except MagmaUpstreamError as exc:
        raise AppError(
            status_code=status.HTTP_502_BAD_GATEWAY,
            code="MAGMA_UPSTREAM_ERROR",
            message=str(exc),
        ) from exc
    except RateLimitExceededError as exc:
        raise AppError(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            code="MAGMA_RATE_LIMITED",
            message=str(exc),
        ) from exc


@router.get("/layers", response_model=MagmaLayerListResponse, operation_id="listMagmaLayers")
async def list_magma_layers(
    magma_client: MagmaClient = Depends(get_magma_client),
) -> MagmaLayerListResponse:
    """Mengembalikan daftar layer resmi MAGMA pada workspace `pmbgi`."""
    return magma_client.list_layers()


@router.get("/layers/{layer_name}", operation_id="getMagmaLayer")
async def get_magma_layer(
    layer_name: str,
    service: Literal["wms", "wfs"] = Query(default="wms"),
    bbox: str | None = Query(default=None),
    width: int = Query(default=512, ge=64, le=2048),
    height: int = Query(default=512, ge=64, le=2048),
    srs: str = Query(default="EPSG:4326"),
    magma_client: MagmaClient = Depends(get_magma_client),
) -> Response:
    """Proksi layer peta kebencanaan `pmbgi:<nama_layer>` melalui server."""
    try:
        payload, content_type, freshness, qualified = await magma_client.fetch_layer(
            layer_name=layer_name,
            service=service,
            bbox=bbox,
            width=width,
            height=height,
            srs=srs,
        )
    except InvalidMagmaLayerError as exc:
        raise AppError(
            status_code=status.HTTP_400_BAD_REQUEST,
            code="INVALID_MAGMA_LAYER",
            message=str(exc),
        ) from exc
    except RateLimitExceededError as exc:
        raise AppError(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            code="MAGMA_RATE_LIMITED",
            message=str(exc),
        ) from exc
    except MagmaUpstreamError as exc:
        raise AppError(
            status_code=status.HTTP_502_BAD_GATEWAY,
            code="MAGMA_UPSTREAM_ERROR",
            message=str(exc),
        ) from exc

    return Response(
        content=payload,
        media_type=content_type,
        headers={
            "X-Magma-Layer": qualified,
            "X-Magma-Freshness": freshness.value,
        },
    )
