"""Skema logistik dan jadwal piket posko."""

import uuid
from datetime import datetime

from pydantic import BaseModel, Field, model_validator

from app.models.enums import StockStatus


class PoskoLogisticItem(BaseModel):
    item_code: str = Field(..., min_length=1, max_length=50)
    item_name: str = Field(..., min_length=1, max_length=120)
    category: str = Field(default="umum", max_length=60)
    quantity: int = Field(..., ge=0)
    unit: str = Field(..., min_length=1, max_length=30)
    stock_status: StockStatus


class PoskoLogisticsResponse(BaseModel):
    posko_id: uuid.UUID
    posko_name: str
    items: list[PoskoLogisticItem]
    updated_at: datetime


class PoskoLogisticsUpdateRequest(BaseModel):
    items: list[PoskoLogisticItem]


class PoskoShiftItem(BaseModel):
    shift_name: str = Field(..., min_length=1, max_length=80)
    volunteer_name: str = Field(..., min_length=1, max_length=120)
    role_label: str = Field(..., min_length=1, max_length=80)
    contact_phone: str | None = Field(default=None, max_length=40)
    starts_at: datetime
    ends_at: datetime
    notes: str | None = Field(default=None, max_length=300)

    @model_validator(mode="after")
    def validate_time_window(self) -> "PoskoShiftItem":
        if self.ends_at <= self.starts_at:
            raise ValueError("ends_at harus lebih besar daripada starts_at")
        return self


class PoskoShiftsResponse(BaseModel):
    posko_id: uuid.UUID
    posko_name: str
    shifts: list[PoskoShiftItem]
    updated_at: datetime


class PoskoShiftsUpdateRequest(BaseModel):
    shifts: list[PoskoShiftItem]
