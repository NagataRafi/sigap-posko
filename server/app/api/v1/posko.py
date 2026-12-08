"""Stub endpoint posko (/posko/{id}/logistics dan /posko/{id}/shifts)."""

import uuid
from datetime import UTC, datetime

from fastapi import APIRouter, Depends, status

from app.api.deps import AuthenticatedUser, require_roles
from app.core.errors import AppError
from app.models.enums import StockStatus, UserRole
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


@router.get(
    "/{posko_id}/logistics",
    response_model=PoskoLogisticsResponse,
    operation_id="getPoskoLogistics",
)
async def get_posko_logistics(posko_id: uuid.UUID) -> PoskoLogisticsResponse:
    """Stub daftar stok logistik posko."""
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
    _user: AuthenticatedUser = Depends(_require_posko_editor),
) -> PoskoLogisticsResponse:
    """Stub pembaruan stok logistik posko."""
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
async def get_posko_shifts(posko_id: uuid.UUID) -> PoskoShiftsResponse:
    """Stub jadwal piket relawan posko."""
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
) -> PoskoShiftsResponse:
    """Stub pembaruan jadwal piket relawan posko."""
    posko_name = _ensure_stub_posko(posko_id)
    return PoskoShiftsResponse(
        posko_id=posko_id,
        posko_name=posko_name,
        shifts=payload.shifts,
        updated_at=datetime.now(UTC),
    )
