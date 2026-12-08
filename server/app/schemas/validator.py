"""Skema antrean validator, keputusan verifikasi, dan log audit."""

import uuid
from datetime import datetime

from pydantic import BaseModel, Field

from app.models.enums import PointStatus, ValidationAction
from app.schemas.point import AssemblyPointDetail


class ValidatorQueueResponse(BaseModel):
    items: list[AssemblyPointDetail]


class ValidatorApproveRequest(BaseModel):
    notes: str | None = Field(default=None, max_length=500)
    checklist_snapshot: dict[str, bool] | None = None


class ValidatorRejectRequest(BaseModel):
    reason: str = Field(..., min_length=5, max_length=500)


class ValidationDecisionResponse(BaseModel):
    point_id: uuid.UUID
    previous_status: PointStatus
    new_status: PointStatus
    action: ValidationAction
    reason: str | None = None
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
