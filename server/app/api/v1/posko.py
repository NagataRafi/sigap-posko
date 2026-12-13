"""Endpoint posko (/posko/{id}/logistics dan /posko/{id}/shifts)."""

import uuid
from datetime import UTC, datetime

from fastapi import APIRouter, Depends, status
from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import AuthenticatedUser, get_optional_db_session, require_roles
from app.core.errors import AppError
from app.models.enums import StockStatus, UserRole
from app.models.posko import Posko, PoskoLogistic, PoskoShift
from app.schemas.posko import (
    PoskoLogisticItem,
    PoskoLogisticsResponse,
    PoskoLogisticsUpdateRequest,
    PoskoShiftItem,
    PoskoShiftsResponse,
    PoskoShiftsUpdateRequest,
)

router = APIRouter(prefix="/posko", tags=["Posko"])
_require_posko_editor = require_roles(UserRole.VALIDATOR, UserRole.ADMIN)

DEMO_POSKO_ID = uuid.UUID("44444444-4444-4444-8444-444444444401")
DEMO_POSKO_NAME = "Posko Siaga Pakembinangun"


def _ensure_stub_posko(posko_id: uuid.UUID) -> str:
    if posko_id != DEMO_POSKO_ID:
        raise AppError(
            status_code=status.HTTP_404_NOT_FOUND,
            code="POSKO_NOT_FOUND",
            message=f"Posko dengan id '{posko_id}' tidak ditemukan.",
        )
    return DEMO_POSKO_NAME


async def _get_db_posko(session: AsyncSession, posko_id: uuid.UUID) -> Posko:
    posko = await session.scalar(select(Posko).where(Posko.id == posko_id))
    if posko is None:
        raise AppError(
            status_code=status.HTTP_404_NOT_FOUND,
            code="POSKO_NOT_FOUND",
            message=f"Posko dengan id '{posko_id}' tidak ditemukan.",
        )
    return posko


@router.get(
    "/{posko_id}/logistics",
    response_model=PoskoLogisticsResponse,
    operation_id="getPoskoLogistics",
)
async def get_posko_logistics(
    posko_id: uuid.UUID,
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> PoskoLogisticsResponse:
    """Daftar stok logistik posko."""
    if session is not None:
        posko = await _get_db_posko(session, posko_id)
        rows = (
            await session.scalars(
                select(PoskoLogistic)
                .where(PoskoLogistic.posko_id == posko_id)
                .order_by(PoskoLogistic.item_code.asc())
            )
        ).all()
        updated_at = max((r.updated_at for r in rows), default=posko.updated_at)
        return PoskoLogisticsResponse(
            posko_id=posko.id,
            posko_name=posko.name,
            items=[
                PoskoLogisticItem(
                    item_code=r.item_code,
                    item_name=r.item_name,
                    category=r.category,
                    quantity=r.quantity,
                    unit=r.unit,
                    stock_status=r.stock_status,
                )
                for r in rows
            ],
            updated_at=updated_at,
        )

    posko_name = _ensure_stub_posko(posko_id)
    return PoskoLogisticsResponse(
        posko_id=posko_id,
        posko_name=posko_name,
        items=[
            PoskoLogisticItem(
                item_code="MASKER_N95",
                item_name="Masker Abu Vulkanik / N95",
                category="kesehatan",
                quantity=250,
                unit="pcs",
                stock_status=StockStatus.AMAN,
            ),
            PoskoLogisticItem(
                item_code="AIR_BERSIH",
                item_name="Air Bersih Galon",
                category="konsumsi",
                quantity=18,
                unit="galon",
                stock_status=StockStatus.MENIPIS,
            ),
            PoskoLogisticItem(
                item_code="OBAT_DASAR",
                item_name="Paket P3K & Obat Dasar",
                category="kesehatan",
                quantity=10,
                unit="paket",
                stock_status=StockStatus.AMAN,
            ),
            PoskoLogisticItem(
                item_code="RADIO_HT",
                item_name="Alat Komunikasi HT",
                category="komunikasi",
                quantity=6,
                unit="unit",
                stock_status=StockStatus.AMAN,
            ),
        ],
        updated_at=datetime(2026, 12, 8, 8, 0, tzinfo=UTC),
    )


@router.put(
    "/{posko_id}/logistics",
    response_model=PoskoLogisticsResponse,
    operation_id="updatePoskoLogistics",
)
async def update_posko_logistics(
    posko_id: uuid.UUID,
    payload: PoskoLogisticsUpdateRequest,
    user: AuthenticatedUser = Depends(_require_posko_editor),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> PoskoLogisticsResponse:
    """Pembaruan stok logistik posko."""
    if session is not None:
        posko = await _get_db_posko(session, posko_id)
        await session.execute(delete(PoskoLogistic).where(PoskoLogistic.posko_id == posko_id))
        for item in payload.items:
            session.add(
                PoskoLogistic(
                    id=uuid.uuid4(),
                    posko_id=posko_id,
                    item_code=item.item_code,
                    item_name=item.item_name,
                    category=item.category,
                    quantity=item.quantity,
                    unit=item.unit,
                    stock_status=item.stock_status,
                    updated_by=user.id,
                )
            )
        await session.commit()
        return PoskoLogisticsResponse(
            posko_id=posko.id,
            posko_name=posko.name,
            items=payload.items,
            updated_at=datetime.now(UTC),
        )

    posko_name = _ensure_stub_posko(posko_id)
    return PoskoLogisticsResponse(
        posko_id=posko_id,
        posko_name=posko_name,
        items=payload.items,
        updated_at=datetime.now(UTC),
    )


@router.get(
    "/{posko_id}/shifts",
    response_model=PoskoShiftsResponse,
    operation_id="getPoskoShifts",
)
async def get_posko_shifts(
    posko_id: uuid.UUID,
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> PoskoShiftsResponse:
    """Daftar jadwal piket relawan posko."""
    if session is not None:
        posko = await _get_db_posko(session, posko_id)
        rows = (
            await session.scalars(
                select(PoskoShift)
                .where(PoskoShift.posko_id == posko_id)
                .order_by(PoskoShift.starts_at.asc())
            )
        ).all()
        updated_at = max((r.updated_at for r in rows), default=posko.updated_at)
        return PoskoShiftsResponse(
            posko_id=posko.id,
            posko_name=posko.name,
            shifts=[
                PoskoShiftItem(
                    shift_name=r.shift_name,
                    volunteer_name=r.volunteer_name,
                    role_label=r.role_label,
                    contact_phone=r.contact_phone,
                    starts_at=r.starts_at,
                    ends_at=r.ends_at,
                    notes=r.notes,
                )
                for r in rows
            ],
            updated_at=updated_at,
        )

    posko_name = _ensure_stub_posko(posko_id)
    return PoskoShiftsResponse(
        posko_id=posko_id,
        posko_name=posko_name,
        shifts=[
            PoskoShiftItem(
                shift_name="Pagi (07:00 - 15:00 WIB)",
                volunteer_name="Siti Rahmawati",
                role_label="Koordinator Logistik",
                contact_phone=None,
                starts_at=datetime(2026, 12, 8, 0, 0, tzinfo=UTC),
                ends_at=datetime(2026, 12, 8, 8, 0, tzinfo=UTC),
                notes="Pengecekan stok air bersih dan masker.",
            ),
            PoskoShiftItem(
                shift_name="Sore (15:00 - 23:00 WIB)",
                volunteer_name="Budi Santoso",
                role_label="Operator Komunikasi HT",
                contact_phone=None,
                starts_at=datetime(2026, 12, 8, 8, 0, tzinfo=UTC),
                ends_at=datetime(2026, 12, 8, 16, 0, tzinfo=UTC),
                notes="Pantau pembaruan informasi resmi PVMBG dan BPBD Sleman.",
            ),
        ],
        updated_at=datetime(2026, 12, 8, 8, 0, tzinfo=UTC),
    )


@router.put(
    "/{posko_id}/shifts",
    response_model=PoskoShiftsResponse,
    operation_id="updatePoskoShifts",
)
async def update_posko_shifts(
    posko_id: uuid.UUID,
    payload: PoskoShiftsUpdateRequest,
    _user: AuthenticatedUser = Depends(_require_posko_editor),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> PoskoShiftsResponse:
    """Pembaruan jadwal piket relawan posko."""
    if session is not None:
        posko = await _get_db_posko(session, posko_id)
        await session.execute(delete(PoskoShift).where(PoskoShift.posko_id == posko_id))
        for s in payload.shifts:
            session.add(
                PoskoShift(
                    id=uuid.uuid4(),
                    posko_id=posko_id,
                    shift_name=s.shift_name,
                    volunteer_name=s.volunteer_name,
                    role_label=s.role_label,
                    contact_phone=s.contact_phone,
                    starts_at=s.starts_at,
                    ends_at=s.ends_at,
                    notes=s.notes,
                )
            )
        await session.commit()
        return PoskoShiftsResponse(
            posko_id=posko.id,
            posko_name=posko.name,
            shifts=payload.shifts,
            updated_at=datetime.now(UTC),
        )

    posko_name = _ensure_stub_posko(posko_id)
    return PoskoShiftsResponse(
        posko_id=posko_id,
        posko_name=posko_name,
        shifts=payload.shifts,
        updated_at=datetime.now(UTC),
    )
