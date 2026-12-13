"""Endpoint proksi rute evakuasi (OSRM/ORS + cache TTL + atribusi OSM)."""

import uuid
from typing import Literal

import httpx
from fastapi import APIRouter, Depends, Query, status
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import get_optional_db_session
from app.api.v1.points import get_stub_points
from app.core.config import Settings, get_settings
from app.core.errors import AppError
from app.models.assembly_point import AssemblyPoint
from app.schemas.route import OSM_ATTRIBUTION, GeoJsonLineString, RouteResponse
from app.services.cache import TTLCache

router = APIRouter(tags=["Route"])

_route_cache: TTLCache[RouteResponse] = TTLCache(default_ttl_seconds=300.0)


async def _fetch_osrm_route(
    *,
    base_url: str,
    from_lat: float,
    from_lng: float,
    to_lat: float,
    to_lng: float,
    mode: Literal["foot", "car"],
    transport: httpx.AsyncBaseTransport | None = None,
) -> tuple[float, float, list[tuple[float, float]]]:
    profile = "foot" if mode == "foot" else "driving"
    url = f"{base_url.rstrip('/')}/route/v1/{profile}/{from_lng},{from_lat};{to_lng},{to_lat}"
    async with httpx.AsyncClient(timeout=10.0, transport=transport) as client:
        res = await client.get(url, params={"overview": "full", "geometries": "geojson"})
        res.raise_for_status()
        data = res.json()

    routes = data.get("routes") or []
    if not routes:
        raise ValueError("OSRM tidak mengembalikan rute yang valid.")
    primary = routes[0]
    raw_coords = (primary.get("geometry") or {}).get("coordinates") or []
    coords = [(float(pt[0]), float(pt[1])) for pt in raw_coords if len(pt) >= 2]
    if len(coords) < 2:
        coords = [(from_lng, from_lat), (to_lng, to_lat)]
    return float(primary["distance"]), float(primary["duration"]), coords


@router.get("/route", response_model=RouteResponse, operation_id="getEvacuationRoute")
async def get_route(
    from_lat: float = Query(..., ge=-90.0, le=90.0),
    from_lng: float = Query(..., ge=-180.0, le=180.0),
    to_point_id: uuid.UUID = Query(...),
    mode: Literal["foot", "car"] = Query(default="foot"),
    settings: Settings = Depends(get_settings),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> RouteResponse:
    """Proksi rute evakuasi dengan lapisan cache TTL dan atribusi OSM."""
    if session is not None:
        stmt = select(
            func.ST_Y(func.geometry(AssemblyPoint.location)).label("lat"),
            func.ST_X(func.geometry(AssemblyPoint.location)).label("lng"),
        ).where(AssemblyPoint.id == to_point_id)
        row = (await session.execute(stmt)).first()
        if row is None:
            raise AppError(
                status_code=status.HTTP_404_NOT_FOUND,
                code="POINT_NOT_FOUND",
                message=f"Titik tujuan '{to_point_id}' tidak ditemukan.",
            )
        to_lat, to_lng = float(row.lat), float(row.lng)
    else:
        point = get_stub_points().get(to_point_id)
        if point is None:
            raise AppError(
                status_code=status.HTTP_404_NOT_FOUND,
                code="POINT_NOT_FOUND",
                message=f"Titik tujuan '{to_point_id}' tidak ditemukan.",
            )
        to_lat, to_lng = point.coordinates.lat, point.coordinates.lng

    cache_key = f"{round(from_lat, 4)}:{round(from_lng, 4)}:{to_point_id}:{mode}"
    cached = _route_cache.get(cache_key)
    if cached is not None:
        return cached.value.model_copy(update={"cached": True})

    if settings.app_env == "test":
        route = RouteResponse(
            to_point_id=to_point_id,
            mode=mode,
            distance_meters=950.0,
            duration_seconds=720.0 if mode == "foot" else 180.0,
            geometry=GeoJsonLineString(
                coordinates=[
                    (from_lng, from_lat),
                    (to_lng, to_lat),
                ]
            ),
            provider=f"{settings.routing_provider}-stub",
            cached=False,
            attribution=OSM_ATTRIBUTION,
        )
    else:
        try:
            distance_m, duration_s, coords = await _fetch_osrm_route(
                base_url=settings.routing_base_url,
                from_lat=from_lat,
                from_lng=from_lng,
                to_lat=to_lat,
                to_lng=to_lng,
                mode=mode,
            )
        except (httpx.HTTPError, KeyError, ValueError) as exc:
            raise AppError(
                status_code=status.HTTP_502_BAD_GATEWAY,
                code="ROUTING_UPSTREAM_ERROR",
                message=f"Gagal mengambil rute dari penyedia ({settings.routing_provider}): {exc}",
            ) from exc

        route = RouteResponse(
            to_point_id=to_point_id,
            mode=mode,
            distance_meters=distance_m,
            duration_seconds=duration_s,
            geometry=GeoJsonLineString(coordinates=coords),
            provider=settings.routing_provider,
            cached=False,
            attribution=OSM_ATTRIBUTION,
        )

    _route_cache.set(cache_key, route, ttl_seconds=float(settings.routing_cache_ttl_seconds))
    return route
