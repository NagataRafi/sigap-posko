"""Stub endpoint proksi rute evakuasi (OSRM/ORS + cache TTL)."""

import uuid
from typing import Literal

from fastapi import APIRouter, Depends, Query, status

from app.api.v1.points import get_stub_points
from app.core.config import Settings, get_settings
from app.core.errors import AppError
from app.schemas.route import OSM_ATTRIBUTION, GeoJsonLineString, RouteResponse
from app.services.cache import TTLCache

router = APIRouter(tags=["Route"])

_route_cache: TTLCache[RouteResponse] = TTLCache(default_ttl_seconds=300.0)


@router.get("/route", response_model=RouteResponse, operation_id="getEvacuationRoute")
async def get_route(
    from_lat: float = Query(..., ge=-90.0, le=90.0),
    from_lng: float = Query(..., ge=-180.0, le=180.0),
    to_point_id: uuid.UUID = Query(...),
    mode: Literal["foot", "car"] = Query(default="foot"),
    settings: Settings = Depends(get_settings),
) -> RouteResponse:
    """Stub proksi rute evakuasi dengan lapisan cache TTL."""
    point = get_stub_points().get(to_point_id)
    if point is None:
        raise AppError(
            status_code=status.HTTP_404_NOT_FOUND,
            code="POINT_NOT_FOUND",
            message=f"Titik tujuan '{to_point_id}' tidak ditemukan.",
        )

    cache_key = f"{round(from_lat, 4)}:{round(from_lng, 4)}:{to_point_id}:{mode}"
    cached = _route_cache.get(cache_key)
    if cached is not None:
        return cached.value.model_copy(update={"cached": True})

    stub_route = RouteResponse(
        to_point_id=to_point_id,
        mode=mode,
        distance_meters=950.0,
        duration_seconds=720.0 if mode == "foot" else 180.0,
        geometry=GeoJsonLineString(
            coordinates=[
                (from_lng, from_lat),
                (point.coordinates.lng, point.coordinates.lat),
            ]
        ),
        provider=f"{settings.routing_provider}-stub",
        cached=False,
        attribution=OSM_ATTRIBUTION,
    )
    _route_cache.set(cache_key, stub_route, ttl_seconds=float(settings.routing_cache_ttl_seconds))
    return stub_route
