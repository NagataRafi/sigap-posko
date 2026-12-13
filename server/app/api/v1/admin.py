"""Endpoint admin untuk persetujuan/penolakan pengajuan validator."""

import uuid
from datetime import UTC, datetime

from fastapi import APIRouter, Body, Depends, Query, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import AuthenticatedUser, get_optional_db_session, require_roles
from app.core.config import Settings, get_settings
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
from app.schemas.magma import MAGMA_SOURCE_NAME
from app.services.magma_client import MagmaUpstreamError, RealMagmaClient
from app.services.magma_store import MagmaSnapshotStore, MagmaTokenStore
from app.services.rate_limiter import MagmaRatePolicy, RateLimitExceededError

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


@router.post(
    "/magma/snapshot",
    operation_id="createMagmaSnapshot",
    include_in_schema=False,
)
async def create_magma_snapshot(
    admin: AuthenticatedUser = Depends(_require_admin),
    settings: Settings = Depends(get_settings),
) -> dict[str, object]:
    """Mengambil data asli MAGMA sekali via RealMagmaClient lalu menyimpannya sebagai snapshot.

    Digunakan bersama `MAGMA_MODE=snapshot` sebagai fallback demo agar presentasi tetap
    memakai data asli MAGMA dengan `fetched_at` yang jujur tanpa memanggil API live berulang.
    """
    _ = admin
    rate_policy = MagmaRatePolicy(
        login_min_interval_seconds=float(settings.magma_login_min_interval_seconds),
        token_ttl_seconds=float(settings.magma_token_ttl_seconds),
        min_poll_interval_seconds=settings.magma_min_poll_interval_seconds,
    )
    client = RealMagmaClient(
        base_url=settings.magma_base_url,
        app_id=settings.magma_app_id.get_secret_value(),
        secret_key=settings.magma_secret_key.get_secret_value(),
        auth_path=settings.magma_auth_path,
        status_path=settings.magma_status_path,
        geoserver_url=settings.magma_geoserver_url,
        rate_policy=rate_policy,
        token_store=MagmaTokenStore(settings.magma_token_store_path),
        cache_ttl_seconds=float(settings.magma_data_cache_ttl_seconds),
        layer_cache_ttl_seconds=float(settings.magma_layer_cache_ttl_seconds),
        stale_max_age_seconds=float(settings.magma_stale_max_age_seconds),
    )
    try:
        result = await client.fetch_status()
    except RateLimitExceededError as exc:
        raise AppError(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            code="MAGMA_RATE_LIMITED",
            message=str(exc),
        ) from exc
    except MagmaUpstreamError as exc:
        raise AppError(
            status_code=status.HTTP_502_BAD_GATEWAY,
            code="MAGMA_UPSTREAM_ERROR",
            message=str(exc),
        ) from exc

    store = MagmaSnapshotStore(settings.magma_snapshot_path)
    store.save(
        fetched_at=result.fetched_at,
        source_path=settings.magma_status_path,
        items=result.items,
    )
    return {
        "source": MAGMA_SOURCE_NAME,
        "source_path": settings.magma_status_path,
        "fetched_at": result.fetched_at.isoformat(),
        "item_count": len(result.items),
        "snapshot_path": str(store.path),
    }
