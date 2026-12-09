"""Stub endpoint validator relawan (/validator/queue, approve, reject, audit, reports)."""

import uuid
from datetime import UTC, datetime

from fastapi import APIRouter, Depends, Query, status

from app.api.deps import (
    AuthenticatedUser,
    assert_validator_region_scope,
    get_validator_scopes,
    require_roles,
)
from app.api.v1.points import (
    BALAI_DESA_ID,
    DEMO_VALIDATOR_ID,
    get_stub_points,
    get_stub_reports,
)
from app.core.errors import AppError
from app.models.enums import PointReportStatus, PointStatus, UserRole, ValidationAction
from app.schemas.point import PointReportListResponse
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
    user: AuthenticatedUser = Depends(_require_validator),
) -> ValidatorQueueResponse:
    """Stub antrean titik kumpul berstatus `community` dalam cakupan wilayah validator.

    Admin dapat melihat seluruh wilayah; validator hanya melihat titik pada `validator_scope`-nya.
    """
    pending = [pt for pt in get_stub_points().values() if pt.status == PointStatus.COMMUNITY]
    if user.role == UserRole.VALIDATOR:
        allowed_codes = {scope.region_code for scope in get_validator_scopes(user)}
        pending = [pt for pt in pending if pt.region_code in allowed_codes]
    return ValidatorQueueResponse(items=pending)


@router.post(
    "/points/{point_id}/approve",
    response_model=ValidationDecisionResponse,
    operation_id="approveAssemblyPoint",
)
async def approve_point(
    point_id: uuid.UUID,
    payload: ValidatorApproveRequest,
    user: AuthenticatedUser = Depends(_require_validator),
) -> ValidationDecisionResponse:
    """Stub persetujuan titik kumpul menjadi `verified_volunteer`.

    Mewajibkan checklist lengkap 6 item dan menegakkan cakupan wilayah validator (403 di luar).
    """
    point = get_stub_points().get(point_id)
    if point is None:
        raise AppError(
            status_code=status.HTTP_404_NOT_FOUND,
            code="POINT_NOT_FOUND",
            message=f"Titik kumpul '{point_id}' tidak ditemukan.",
        )

    assert_validator_region_scope(user, point.region_code)

    return ValidationDecisionResponse(
        point_id=point_id,
        previous_status=point.status,
        new_status=PointStatus.VERIFIED_VOLUNTEER,
        action=ValidationAction.APPROVE,
        reason=payload.notes,
        checklist=payload.checklist,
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
    """Stub penolakan usulan titik kumpul dengan alasan wajib & cek cakupan wilayah."""
    point = get_stub_points().get(point_id)
    if point is None:
        raise AppError(
            status_code=status.HTTP_404_NOT_FOUND,
            code="POINT_NOT_FOUND",
            message=f"Titik kumpul '{point_id}' tidak ditemukan.",
        )

    assert_validator_region_scope(user, point.region_code)

    return ValidationDecisionResponse(
        point_id=point_id,
        previous_status=point.status,
        new_status=PointStatus.REJECTED,
        action=ValidationAction.REJECT,
        reason=payload.reason,
        checklist=None,
        validator_id=user.id,
        decided_at=datetime.now(UTC),
    )


@router.get("/audit", response_model=ValidationAuditResponse, operation_id="getValidatorAuditLog")
async def get_validator_audit(
    user: AuthenticatedUser = Depends(_require_validator),
) -> ValidationAuditResponse:
    """Stub riwayat log audit verifikasi relawan (memuat checklist 6 butir lengkap)."""
    points = get_stub_points()
    items = [
        ValidationLogItem(
            id=uuid.UUID("33333333-3333-4333-8333-333333333301"),
            point_id=BALAI_DESA_ID,
            validator_id=DEMO_VALIDATOR_ID,
            action=ValidationAction.APPROVE,
            previous_status=PointStatus.COMMUNITY,
            new_status=PointStatus.VERIFIED_VOLUNTEER,
            reason="Verifikasi fisik lengkap: akses aman, air bersih & MCK tersedia.",
            checklist_snapshot={
                "capacity_ok": True,
                "water_ok": True,
                "toilet_ok": True,
                "disability_access_ok": True,
                "fire_protection_ok": True,
                "hazard_distance_ok": True,
            },
            created_at=datetime(2026, 12, 8, 8, 0, tzinfo=UTC),
        )
    ]
    if user.role == UserRole.VALIDATOR:
        allowed_codes = {scope.region_code for scope in get_validator_scopes(user)}
        items = [
            item
            for item in items
            if (pt := points.get(item.point_id)) is not None and pt.region_code in allowed_codes
        ]
    return ValidationAuditResponse(items=items)


@router.get("/reports", response_model=PointReportListResponse, operation_id="getValidatorReports")
async def get_validator_reports(
    report_status: PointReportStatus | None = Query(default=None, alias="status"),
    user: AuthenticatedUser = Depends(_require_validator),
) -> PointReportListResponse:
    """Stub daftar laporan kondisi titik di bawah cakupan wilayah validator (admin bebas)."""
    reports = get_stub_reports()
    if user.role == UserRole.VALIDATOR:
        allowed_codes = {scope.region_code for scope in get_validator_scopes(user)}
        reports = [r for r in reports if r.point_region_code in allowed_codes]
    if report_status is not None:
        reports = [r for r in reports if r.status == report_status]
    return PointReportListResponse(items=reports)
