"""Skema status aktivitas kebencanaan geologi dari MAGMA Indonesia, PVMBG."""

from datetime import datetime
from typing import Literal

from pydantic import BaseModel, Field

from app.models.enums import MagmaFreshness, MagmaMode
from app.schemas.common import Coordinates

MAGMA_SOURCE_NAME: Literal["MAGMA Indonesia, PVMBG"] = "MAGMA Indonesia, PVMBG"
PMBGI_WORKSPACE = "pmbgi"
MAGMA_DISCLAIMER = (
    "Bukan kanal peringatan resmi. Rujuk selalu informasi resmi "
    "MAGMA Indonesia (PVMBG) dan BPBD setempat."
)


class MagmaLayerInfo(BaseModel):
    name: str
    qualified_name: str
    title: str
    category: str
    is_dynamic_monthly: bool = False


class MagmaLayerListResponse(BaseModel):
    workspace: str = PMBGI_WORKSPACE
    source: Literal["MAGMA Indonesia, PVMBG"] = MAGMA_SOURCE_NAME
    disclaimer: str = MAGMA_DISCLAIMER
    layers: list[MagmaLayerInfo]


class MagmaStatusItem(BaseModel):
    id: str
    source: Literal["MAGMA Indonesia, PVMBG"] = MAGMA_SOURCE_NAME
    issued_at: datetime
    fetched_at: datetime
    freshness: MagmaFreshness
    raw_text: str = Field(
        ...,
        description="Teks sumber asli apa adanya tanpa skala atau interpretasi tambahan.",
    )
    name: str
    hazard_type: str
    region: str
    coordinates: Coordinates
    is_sample: bool = False
    sample_label: str | None = None


class MagmaStatusListResponse(BaseModel):
    mode: MagmaMode
    disclaimer: str = MAGMA_DISCLAIMER
    fetched_at: datetime
    items: list[MagmaStatusItem]
