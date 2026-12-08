"""Model tabel posko, posko_logistics, dan posko_shifts."""

import uuid
from datetime import datetime

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    DateTime,
    Enum,
    ForeignKey,
    Integer,
    String,
    Text,
    UniqueConstraint,
    func,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.enums import StockStatus


class Posko(Base):
    __tablename__ = "posko"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    assembly_point_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("assembly_points.id", ondelete="SET NULL"),
        nullable=True,
        unique=True,
    )
    name: Mapped[str] = mapped_column(String(160), nullable=False)
    region: Mapped[str] = mapped_column(String(160), nullable=False)
    contact_phone: Mapped[str | None] = mapped_column(String(40), nullable=True)
    is_active: Mapped[bool] = mapped_column(
        Boolean,
        nullable=False,
        default=True,
        server_default="true",
    )
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        onupdate=func.now(),
    )

    logistics: Mapped[list["PoskoLogistic"]] = relationship(
        back_populates="posko",
        cascade="all, delete-orphan",
    )
    shifts: Mapped[list["PoskoShift"]] = relationship(
        back_populates="posko",
        cascade="all, delete-orphan",
    )


class PoskoLogistic(Base):
    __tablename__ = "posko_logistics"
    __table_args__ = (
        CheckConstraint("quantity >= 0", name="quantity_non_negative"),
        UniqueConstraint("posko_id", "item_code", name="posko_item_code"),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    posko_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("posko.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    item_code: Mapped[str] = mapped_column(String(50), nullable=False)
    item_name: Mapped[str] = mapped_column(String(120), nullable=False)
    category: Mapped[str] = mapped_column(
        String(60), nullable=False, default="umum", server_default="umum"
    )
    quantity: Mapped[int] = mapped_column(Integer, nullable=False, default=0, server_default="0")
    unit: Mapped[str] = mapped_column(String(30), nullable=False)
    stock_status: Mapped[StockStatus] = mapped_column(
        Enum(StockStatus, name="stock_status_enum", values_callable=lambda e: [m.value for m in e]),
        nullable=False,
        default=StockStatus.AMAN,
        server_default=StockStatus.AMAN.value,
    )
    updated_by: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="SET NULL"),
        nullable=True,
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        onupdate=func.now(),
    )

    posko: Mapped["Posko"] = relationship(back_populates="logistics")


class PoskoShift(Base):
    __tablename__ = "posko_shifts"
    __table_args__ = (CheckConstraint("ends_at > starts_at", name="shift_time_order"),)

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    posko_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("posko.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    shift_name: Mapped[str] = mapped_column(String(80), nullable=False)
    volunteer_name: Mapped[str] = mapped_column(String(120), nullable=False)
    role_label: Mapped[str] = mapped_column(String(80), nullable=False)
    contact_phone: Mapped[str | None] = mapped_column(String(40), nullable=True)
    starts_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    ends_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    updated_by: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="SET NULL"),
        nullable=True,
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        onupdate=func.now(),
    )

    posko: Mapped["Posko"] = relationship(back_populates="shifts")
