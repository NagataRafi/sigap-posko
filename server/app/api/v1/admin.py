"""Stub endpoint admin untuk persetujuan/penolakan pengajuan validator."""

import uuid
from datetime import UTC, datetime

from fastapi import APIRouter, Body, Depends, Query, status

from app.api.deps import AuthenticatedUser, require_roles
from app.core.errors import AppError
from app.models.enums import UserRole, ValidatorRequestStatus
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


@router.get(
    "/validator-requests",
    response_model=ValidatorRequestListResponse,
    operation_id="listValidatorRequests",
)
async def list_validator_requests(
    req_status: ValidatorRequestStatus | None = Query(default=None, alias="status"),
    _admin: AuthenticatedUser = Depends(_require_admin),
) -> ValidatorRequestListResponse:
    """Stub daftar pengajuan peran validator (khusus admin)."""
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
) -> ValidatorRequestResponse:
    """Stub persetujuan pengajuan validator oleh admin."""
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
) -> ValidatorRequestResponse:
    """Stub penolakan pengajuan validator oleh admin dengan alasan wajib."""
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
