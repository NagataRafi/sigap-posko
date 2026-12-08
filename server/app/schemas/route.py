"""Skema proksi rute evakuasi (OSRM/ORS + cache)."""

import uuid
from typing import Literal

from pydantic import BaseModel

OSM_ATTRIBUTION: Literal["© OpenStreetMap contributors"] = "© OpenStreetMap contributors"


class GeoJsonLineString(BaseModel):
    type: Literal["LineString"] = "LineString"
    coordinates: list[tuple[float, float]]


class RouteResponse(BaseModel):
    to_point_id: uuid.UUID
    mode: Literal["foot", "car"]
    distance_meters: float
    duration_seconds: float
    geometry: GeoJsonLineString
    provider: str
    cached: bool
    attribution: Literal["© OpenStreetMap contributors"] = OSM_ATTRIBUTION
