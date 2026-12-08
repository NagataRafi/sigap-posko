"""Stub endpoint validator relawan (/validator/queue, approve, reject, audit)."""

import uuid
from datetime import UTC, datetime

from fastapi import APIRouter, Body, Depends, status

from app.api.deps import AuthenticatedUser, require_roles
from app.api.v1.points import (
    BALAI_DESA_ID,
    DEMO_VALIDATOR_ID,
    get_stub_points,
)
from app.core.errors import AppError
from app.models.enums import PointStatus, UserRole, ValidationAction
from app.schemas.validator import (
    ValidationAuditResponse,
    ValidationDecisionResponse,
    ValidationLogItem,
    ValidatorApproveRequest,
    ValidatorQueueResponse,
    ValidatorRejectRequest,
)

router = APIRouter(prefix="/validator", tags=["Validator"])
_require_validator = require_roles(UserRole.VALIDATOR, UserRole.ADMIN)


@router.get("/queue", response_model=ValidatorQueueResponse, operation_id="getValidatorQueue")
async def get_validator_queue(
    _user: AuthenticatedUser = Depends(_require_validator),
) -> ValidatorQueueResponse:
    """Stub antrean titik kumpul berstatus `community` yang menunggu verifikasi."""
    pending = [pt for pt in get_stub_points().values() if pt.status == PointStatus.COMMUNITY]
    return ValidatorQueueResponse(items=pending)


@router.post(
    "/points/{point_id}/approve",
    response_model=ValidationDecisionResponse,
    operation_id="approveAssemblyPoint",
)
async def approve_point(
    point_id: uuid.UUID,
    payload: ValidatorApproveRequest | None = Body(default=None),
    user: AuthenticatedUser = Depends(_require_validator),
) -> ValidationDecisionResponse:
    """Stub persetujuan titik kumpul menjadi `verified_volunteer`."""
    _ = payload
    point = get_stub_points().get(point_id)
    if point is None:
        raise AppError(
            status_code=status.HTTP_404_NOT_FOUND,
            code="POINT_NOT_FOUND",
            message=f"Titik kumpul '{point_id}' tidak ditemukan.",
        )

    return ValidationDecisionResponse(
        point_id=point_id,
        previous_status=point.status,
        new_status=PointStatus.VERIFIED_VOLUNTEER,
        action=ValidationAction.APPROVE,
        reason=payload.notes if payload else None,
        validator_id=user.id,
        decided_at=datetime.now(UTC),
    )


@router.post(
    "/points/{point_id}/reject",
    response_model=ValidationDecisionResponse,
    operation_id="rejectAssemblyPoint",
)
async def reject_point(
    point_id: uuid.UUID,
    payload: ValidatorRejectRequest,
    user: AuthenticatedUser = Depends(_require_validator),
) -> ValidationDecisionResponse:
    """Stub penolakan usulan titik kumpul dengan alasan wajib."""
    point = get_stub_points().get(point_id)
    if point is None:
        raise AppError(
            status_code=status.HTTP_404_NOT_FOUND,
            code="POINT_NOT_FOUND",
            message=f"Titik kumpul '{point_id}' tidak ditemukan.",
        )

    return ValidationDecisionResponse(
        point_id=point_id,
        previous_status=point.status,
        new_status=PointStatus.REJECTED,
        action=ValidationAction.REJECT,
        reason=payload.reason,
        validator_id=user.id,
        decided_at=datetime.now(UTC),
    )


@router.get("/audit", response_model=ValidationAuditResponse, operation_id="getValidatorAuditLog")
async def get_validator_audit(
    _user: AuthenticatedUser = Depends(_require_validator),
) -> ValidationAuditResponse:
    """Stub riwayat log audit verifikasi relawan."""
    return ValidationAuditResponse(
        items=[
            ValidationLogItem(
                id=uuid.UUID("33333333-3333-4333-8333-333333333301"),
                point_id=BALAI_DESA_ID,
                validator_id=DEMO_VALIDATOR_ID,
                action=ValidationAction.APPROVE,
                previous_status=PointStatus.COMMUNITY,
                new_status=PointStatus.VERIFIED_VOLUNTEER,
                reason="Verifikasi fisik lengkap: akses aman, air bersih & MCK tersedia.",
                checklist_snapshot={
                    "lokasi_aman": True,
                    "akses_kendaraan": True,
                    "air_dan_mck": True,
                    "kapasitas_sesuai": True,
                },
                created_at=datetime(2026, 12, 8, 8, 0, tzinfo=UTC),
            )
        ]
    )
