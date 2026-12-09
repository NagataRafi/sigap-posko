"""Skema antrean validator, checklist wajib persetujuan, keputusan, dan log audit."""

import uuid
from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field

from app.models.enums import PointStatus, ValidationAction
from app.schemas.point import AssemblyPointDetail


class ValidatorApprovalChecklist(BaseModel):
    """Enam butir pengecekan lapangan wajib saat menyetujui titik kumpul."""

    model_config = ConfigDict(extra="forbid")

    capacity_ok: bool
    water_ok: bool
    toilet_ok: bool
    disability_access_ok: bool
    fire_protection_ok: bool
    hazard_distance_ok: bool


class ValidatorQueueResponse(BaseModel):
    items: list[AssemblyPointDetail]


class ValidatorApproveRequest(BaseModel):
    """Body wajib untuk POST /validator/points/{id}/approve."""

    model_config = ConfigDict(extra="forbid")

    checklist: ValidatorApprovalChecklist
    notes: str | None = Field(default=None, max_length=500)


class ValidatorRejectRequest(BaseModel):
    reason: str = Field(..., min_length=5, max_length=500)


class ValidationDecisionResponse(BaseModel):
    point_id: uuid.UUID
    previous_status: PointStatus
    new_status: PointStatus
    action: ValidationAction
    reason: str | None = None
    checklist: ValidatorApprovalChecklist | None = None
    validator_id: uuid.UUID
    decided_at: datetime


class ValidationLogItem(BaseModel):
    id: uuid.UUID
    point_id: uuid.UUID
    validator_id: uuid.UUID
    action: ValidationAction
    previous_status: PointStatus
    new_status: PointStatus
    reason: str | None = None
    checklist_snapshot: dict[str, bool] | None = None
    created_at: datetime


class ValidationAuditResponse(BaseModel):
    items: list[ValidationLogItem]
