"""Skema titik kumpul evakuasi, foto lapangan, dan laporan kondisi titik."""

import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field

from app.models.enums import PointCategory, PointReportStatus, PointReportType, PointStatus
from app.schemas.common import Coordinates

PublicPointStatus = Literal["community", "verified_volunteer"]

STATUS_LABELS: dict[PointStatus, str] = {
    PointStatus.COMMUNITY: "Usulan Komunitas (Menunggu Verifikasi)",
    PointStatus.VERIFIED_VOLUNTEER: "Terverifikasi Relawan",
    PointStatus.REJECTED: "Ditolak Relawan",
}


class PointPhotoResponse(BaseModel):
    id: uuid.UUID
    point_id: uuid.UUID
    content_type: Literal["image/jpeg", "image/png"]
    size_bytes: int = Field(..., ge=1)
    width: int = Field(..., ge=1)
    height: int = Field(..., ge=1)
    url: str
    created_at: datetime


class AssemblyPointSummary(BaseModel):
    id: uuid.UUID
    name: str
    status: PointStatus
    status_label: str
    category: PointCategory
    capacity: int = Field(..., ge=0)
    has_water: bool
    has_sanitation: bool
    is_disability_accessible: bool
    address: str | None = None
    region_code: str | None = None
    region_name: str | None = None
    coordinates: Coordinates
    distance_km: float | None = None
    verified_at: datetime | None = None
    created_at: datetime


class AssemblyPointDetail(AssemblyPointSummary):
    description: str | None = None
    created_by: uuid.UUID | None = None
    verified_by: uuid.UUID | None = None
    photos: list[PointPhotoResponse] = Field(default_factory=list)


class StatusCapacitySummary(BaseModel):
    count: int = Field(..., ge=0)
    total_capacity: int = Field(..., ge=0)


class CapacityByStatus(BaseModel):
    community: StatusCapacitySummary
    verified_volunteer: StatusCapacitySummary


class AssemblyPointListResponse(BaseModel):
    items: list[AssemblyPointSummary]
    summary_by_status: CapacityByStatus


class AssemblyPointCreateRequest(BaseModel):
    name: str = Field(..., min_length=3, max_length=160)
    description: str | None = Field(default=None, max_length=1000)
    category: PointCategory
    capacity: int = Field(..., ge=0, le=100000)
    has_water: bool = False
    has_sanitation: bool = False
    is_disability_accessible: bool = False
    address: str | None = Field(default=None, max_length=300)
    region_code: str | None = Field(default=None, min_length=2, max_length=32)
    region_name: str | None = Field(default=None, min_length=2, max_length=160)
    coordinates: Coordinates


class PointReportCreateRequest(BaseModel):
    type: PointReportType
    note: str | None = Field(default=None, max_length=1000)
    photo: str | None = Field(default=None, max_length=500)


class PointReportResponse(BaseModel):
    id: uuid.UUID
    point_id: uuid.UUID
    point_region_code: str | None = None
    reporter_id: uuid.UUID | None = None
    type: PointReportType
    note: str | None = None
    photo: str | None = None
    status: PointReportStatus
    created_at: datetime
    resolved_at: datetime | None = None


class PointReportListResponse(BaseModel):
    items: list[PointReportResponse]
