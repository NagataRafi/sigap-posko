"""Endpoint admin untuk persetujuan/penolakan pengajuan validator."""

import uuid
from datetime import UTC, datetime

from fastapi import APIRouter, Body, Depends, Query, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import AuthenticatedUser, get_optional_db_session, require_roles
from app.core.errors import AppError
from app.models.enums import UserRole, ValidatorRequestStatus
from app.models.user import User
from app.models.validator_request import ValidatorRequest
from app.models.validator_scope import ValidatorScope
from app.schemas.auth import (
    AdminValidatorRequestApproveRequest,
    AdminValidatorRequestRejectRequest,
    ValidatorRequestListResponse,
    ValidatorRequestResponse,
)

router = APIRouter(prefix="/admin", tags=["Admin"])
_require_admin = require_roles(UserRole.ADMIN)

DEMO_VALIDATOR_REQUEST_ID = uuid.UUID("55555555-5555-4555-8555-555555555501")
DEMO_WARGA_ID = uuid.UUID("11111111-1111-4111-8111-111111111101")


def get_stub_validator_requests() -> dict[uuid.UUID, ValidatorRequestResponse]:
    """Menyediakan fixture stub pengajuan validator untuk pengujian kontrak."""
    seeded_at = datetime(2026, 12, 8, 8, 15, tzinfo=UTC)
    return {
        DEMO_VALIDATOR_REQUEST_ID: ValidatorRequestResponse(
            id=DEMO_VALIDATOR_REQUEST_ID,
            user_id=DEMO_WARGA_ID,
            region_code="34.04",
            region_name="Kabupaten Sleman, DI Yogyakarta",
            organization="FPRB Pakembinangun",
            document_proof_url="https://docs.sigap-posko.local/surat-tugas-demo.pdf",
            notes="Surat tugas relawan desa siaga bencana.",
            status=ValidatorRequestStatus.PENDING,
            reviewed_by=None,
            reviewed_at=None,
            rejection_reason=None,
            created_at=seeded_at,
        )
    }


def _to_response(req: ValidatorRequest) -> ValidatorRequestResponse:
    return ValidatorRequestResponse(
        id=req.id,
        user_id=req.user_id,
        region_code=req.region_code,
        region_name=req.region_name,
        organization=req.organization,
        document_proof_url=req.document_proof_url,
        notes=req.notes,
        status=req.status,
        reviewed_by=req.reviewed_by,
        reviewed_at=req.reviewed_at,
        rejection_reason=req.rejection_reason,
        created_at=req.created_at,
    )


@router.get(
    "/validator-requests",
    response_model=ValidatorRequestListResponse,
    operation_id="listValidatorRequests",
)
async def list_validator_requests(
    req_status: ValidatorRequestStatus | None = Query(default=None, alias="status"),
    _admin: AuthenticatedUser = Depends(_require_admin),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> ValidatorRequestListResponse:
    """Daftar pengajuan peran validator (khusus admin)."""
    if session is not None:
        stmt = select(ValidatorRequest).order_by(ValidatorRequest.created_at.desc())
        if req_status is not None:
            stmt = stmt.where(ValidatorRequest.status == req_status)
        rows = (await session.scalars(stmt)).all()
        return ValidatorRequestListResponse(items=[_to_response(row) for row in rows])

    items = list(get_stub_validator_requests().values())
    if req_status is not None:
        items = [item for item in items if item.status == req_status]
    return ValidatorRequestListResponse(items=items)


@router.post(
    "/validator-requests/{request_id}/approve",
    response_model=ValidatorRequestResponse,
    operation_id="approveValidatorRequest",
)
async def approve_validator_request(
    request_id: uuid.UUID,
    payload: AdminValidatorRequestApproveRequest | None = Body(default=None),
    admin: AuthenticatedUser = Depends(_require_admin),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> ValidatorRequestResponse:
    """Persetujuan pengajuan validator oleh admin: naikkan peran + beri cakupan wilayah."""
    if session is not None:
        req = await session.scalar(
            select(ValidatorRequest).where(ValidatorRequest.id == request_id)
        )
        if req is None:
            raise AppError(
                status_code=status.HTTP_404_NOT_FOUND,
                code="VALIDATOR_REQUEST_NOT_FOUND",
                message=f"Pengajuan validator '{request_id}' tidak ditemukan.",
            )
        req.status = ValidatorRequestStatus.APPROVED
        if payload and payload.notes:
            req.notes = payload.notes
        req.reviewed_by = admin.id
        req.reviewed_at = datetime.now(UTC)
        req.rejection_reason = None

        target_user = await session.scalar(select(User).where(User.id == req.user_id))
        if target_user is not None and target_user.role == UserRole.WARGA:
            target_user.role = UserRole.VALIDATOR

        existing_scope = await session.scalar(
            select(ValidatorScope).where(
                ValidatorScope.user_id == req.user_id,
                ValidatorScope.region_code == req.region_code,
            )
        )
        if existing_scope is None:
            session.add(
                ValidatorScope(
                    id=uuid.uuid4(),
                    user_id=req.user_id,
                    region_code=req.region_code,
                    region_name=req.region_name,
                )
            )
        await session.commit()
        await session.refresh(req)
        return _to_response(req)

    req = get_stub_validator_requests().get(request_id)
    if req is None:
        raise AppError(
            status_code=status.HTTP_404_NOT_FOUND,
            code="VALIDATOR_REQUEST_NOT_FOUND",
            message=f"Pengajuan validator '{request_id}' tidak ditemukan.",
        )

    return req.model_copy(
        update={
            "status": ValidatorRequestStatus.APPROVED,
            "notes": payload.notes if payload and payload.notes else req.notes,
            "reviewed_by": admin.id,
            "reviewed_at": datetime.now(UTC),
            "rejection_reason": None,
        }
    )


@router.post(
    "/validator-requests/{request_id}/reject",
    response_model=ValidatorRequestResponse,
    operation_id="rejectValidatorRequest",
)
async def reject_validator_request(
    request_id: uuid.UUID,
    payload: AdminValidatorRequestRejectRequest,
    admin: AuthenticatedUser = Depends(_require_admin),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> ValidatorRequestResponse:
    """Penolakan pengajuan validator oleh admin dengan alasan wajib."""
    if session is not None:
        req = await session.scalar(
            select(ValidatorRequest).where(ValidatorRequest.id == request_id)
        )
        if req is None:
            raise AppError(
                status_code=status.HTTP_404_NOT_FOUND,
                code="VALIDATOR_REQUEST_NOT_FOUND",
                message=f"Pengajuan validator '{request_id}' tidak ditemukan.",
            )
        req.status = ValidatorRequestStatus.REJECTED
        req.reviewed_by = admin.id
        req.reviewed_at = datetime.now(UTC)
        req.rejection_reason = payload.reason
        await session.commit()
        await session.refresh(req)
        return _to_response(req)

    req = get_stub_validator_requests().get(request_id)
    if req is None:
        raise AppError(
            status_code=status.HTTP_404_NOT_FOUND,
            code="VALIDATOR_REQUEST_NOT_FOUND",
            message=f"Pengajuan validator '{request_id}' tidak ditemukan.",
        )

    return req.model_copy(
        update={
            "status": ValidatorRequestStatus.REJECTED,
            "reviewed_by": admin.id,
            "reviewed_at": datetime.now(UTC),
            "rejection_reason": payload.reason,
        }
    )
