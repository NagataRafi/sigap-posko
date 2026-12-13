"""Endpoint validator relawan (/validator/queue, approve, reject, audit, reports)."""

import uuid
from datetime import UTC, datetime

from fastapi import APIRouter, Depends, Query, status
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import (
    AuthenticatedUser,
    assert_validator_region_scope,
    get_optional_db_session,
    get_validator_scopes,
    require_roles,
)
from app.api.v1.points import (
    BALAI_DESA_ID,
    DEMO_VALIDATOR_ID,
    _point_to_summary,
    get_stub_points,
    get_stub_reports,
)
from app.core.errors import AppError
from app.models.assembly_point import AssemblyPoint
from app.models.enums import PointReportStatus, PointStatus, UserRole, ValidationAction
from app.models.point_report import PointReport
from app.models.validation_log import ValidationLog
from app.models.validator_scope import ValidatorScope
from app.schemas.point import PointReportListResponse, PointReportResponse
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


async def _get_db_allowed_regions(session: AsyncSession, user: AuthenticatedUser) -> set[str]:
    rows = (
        await session.scalars(
            select(ValidatorScope.region_code).where(ValidatorScope.user_id == user.id)
        )
    ).all()
    return set(rows)


async def _assert_db_region_scope(
    session: AsyncSession, user: AuthenticatedUser, region_code: str | None
) -> None:
    if user.role == UserRole.ADMIN:
        return
    allowed = await _get_db_allowed_regions(session, user)
    if not region_code or region_code not in allowed:
        raise AppError(
            status_code=status.HTTP_403_FORBIDDEN,
            code="OUT_OF_REGION_SCOPE",
            message=(
                "Akses ditolak. Titik kumpul berada di luar cakupan wilayah validator Anda "
                f"(region_code='{region_code or 'tidak_diketahui'}')."
            ),
        )


@router.get("/queue", response_model=ValidatorQueueResponse, operation_id="getValidatorQueue")
async def get_validator_queue(
    user: AuthenticatedUser = Depends(_require_validator),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> ValidatorQueueResponse:
    """Antrean titik kumpul berstatus `community` dalam cakupan wilayah validator."""
    if session is not None:
        stmt = select(
            AssemblyPoint,
            func.ST_Y(func.geometry(AssemblyPoint.location)).label("lat"),
            func.ST_X(func.geometry(AssemblyPoint.location)).label("lng"),
        ).where(AssemblyPoint.status == PointStatus.COMMUNITY)
        if user.role == UserRole.VALIDATOR:
            allowed_codes = await _get_db_allowed_regions(session, user)
            if not allowed_codes:
                return ValidatorQueueResponse(items=[])
            stmt = stmt.where(AssemblyPoint.region_code.in_(allowed_codes))
        rows = (await session.execute(stmt.order_by(AssemblyPoint.created_at.asc()))).all()
        return ValidatorQueueResponse(
            items=[
                _point_to_summary(row.AssemblyPoint, float(row.lat), float(row.lng)) for row in rows
            ]
        )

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
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> ValidationDecisionResponse:
    """Persetujuan titik kumpul menjadi `verified_volunteer` + tulis log audit."""
    if session is not None:
        pt = await session.scalar(select(AssemblyPoint).where(AssemblyPoint.id == point_id))
        if pt is None:
            raise AppError(
                status_code=status.HTTP_404_NOT_FOUND,
                code="POINT_NOT_FOUND",
                message=f"Titik kumpul '{point_id}' tidak ditemukan.",
            )
        await _assert_db_region_scope(session, user, pt.region_code)

        prev_status = pt.status
        now = datetime.now(UTC)
        pt.status = PointStatus.VERIFIED_VOLUNTEER
        pt.verified_by = user.id
        pt.verified_at = now

        log_row = ValidationLog(
            id=uuid.uuid4(),
            point_id=pt.id,
            validator_id=user.id,
            action=ValidationAction.APPROVE,
            previous_status=prev_status,
            new_status=PointStatus.VERIFIED_VOLUNTEER,
            reason=payload.notes,
            checklist_snapshot=payload.checklist.model_dump(),
        )
        session.add(log_row)
        await session.commit()

        return ValidationDecisionResponse(
            point_id=point_id,
            previous_status=prev_status,
            new_status=PointStatus.VERIFIED_VOLUNTEER,
            action=ValidationAction.APPROVE,
            reason=payload.notes,
            checklist=payload.checklist,
            validator_id=user.id,
            decided_at=now,
        )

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
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> ValidationDecisionResponse:
    """Penolakan usulan titik kumpul dengan alasan wajib & cek cakupan wilayah."""
    if session is not None:
        pt = await session.scalar(select(AssemblyPoint).where(AssemblyPoint.id == point_id))
        if pt is None:
            raise AppError(
                status_code=status.HTTP_404_NOT_FOUND,
                code="POINT_NOT_FOUND",
                message=f"Titik kumpul '{point_id}' tidak ditemukan.",
            )
        await _assert_db_region_scope(session, user, pt.region_code)

        prev_status = pt.status
        now = datetime.now(UTC)
        pt.status = PointStatus.REJECTED

        log_row = ValidationLog(
            id=uuid.uuid4(),
            point_id=pt.id,
            validator_id=user.id,
            action=ValidationAction.REJECT,
            previous_status=prev_status,
            new_status=PointStatus.REJECTED,
            reason=payload.reason,
            checklist_snapshot=None,
        )
        session.add(log_row)
        await session.commit()

        return ValidationDecisionResponse(
            point_id=point_id,
            previous_status=prev_status,
            new_status=PointStatus.REJECTED,
            action=ValidationAction.REJECT,
            reason=payload.reason,
            checklist=None,
            validator_id=user.id,
            decided_at=now,
        )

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
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> ValidationAuditResponse:
    """Riwayat log audit verifikasi relawan (memuat checklist 6 butir lengkap)."""
    if session is not None:
        stmt = select(ValidationLog, AssemblyPoint.region_code).join(
            AssemblyPoint, ValidationLog.point_id == AssemblyPoint.id
        )
        if user.role == UserRole.VALIDATOR:
            allowed_codes = await _get_db_allowed_regions(session, user)
            if not allowed_codes:
                return ValidationAuditResponse(items=[])
            stmt = stmt.where(AssemblyPoint.region_code.in_(allowed_codes))
        rows = (await session.execute(stmt.order_by(ValidationLog.created_at.desc()))).all()
        return ValidationAuditResponse(
            items=[
                ValidationLogItem(
                    id=row.ValidationLog.id,
                    point_id=row.ValidationLog.point_id,
                    validator_id=row.ValidationLog.validator_id,
                    action=row.ValidationLog.action,
                    previous_status=row.ValidationLog.previous_status,
                    new_status=row.ValidationLog.new_status,
                    reason=row.ValidationLog.reason,
                    checklist_snapshot=row.ValidationLog.checklist_snapshot,
                    created_at=row.ValidationLog.created_at,
                )
                for row in rows
            ]
        )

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
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> PointReportListResponse:
    """Daftar laporan kondisi titik di bawah cakupan wilayah validator (admin bebas)."""
    if session is not None:
        stmt = select(PointReport, AssemblyPoint.region_code).join(
            AssemblyPoint, PointReport.point_id == AssemblyPoint.id
        )
        if user.role == UserRole.VALIDATOR:
            allowed_codes = await _get_db_allowed_regions(session, user)
            if not allowed_codes:
                return PointReportListResponse(items=[])
            stmt = stmt.where(AssemblyPoint.region_code.in_(allowed_codes))
        if report_status is not None:
            stmt = stmt.where(PointReport.status == report_status)
        rows = (await session.execute(stmt.order_by(PointReport.created_at.desc()))).all()
        return PointReportListResponse(
            items=[
                PointReportResponse(
                    id=row.PointReport.id,
                    point_id=row.PointReport.point_id,
                    point_region_code=row.region_code,
                    reporter_id=row.PointReport.reporter_id,
                    type=row.PointReport.type,
                    note=row.PointReport.note,
                    photo=row.PointReport.photo_url,
                    status=row.PointReport.status,
                    created_at=row.PointReport.created_at,
                    resolved_at=row.PointReport.resolved_at,
                )
                for row in rows
            ]
        )

    reports = get_stub_reports()
    if user.role == UserRole.VALIDATOR:
        allowed_codes = {scope.region_code for scope in get_validator_scopes(user)}
        reports = [r for r in reports if r.point_region_code in allowed_codes]
    if report_status is not None:
        reports = [r for r in reports if r.status == report_status]
    return PointReportListResponse(items=reports)
