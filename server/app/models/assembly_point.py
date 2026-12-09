"""Model tabel assembly_points dengan kolom PostGIS geography(POINT, 4326)."""

import uuid
from datetime import datetime
from typing import TYPE_CHECKING, Any

from geoalchemy2 import Geography
from sqlalchemy import (
    Boolean,
    CheckConstraint,
    DateTime,
    Enum,
    ForeignKey,
    Index,
    Integer,
    String,
    Text,
    func,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base
from app.models.enums import PointCategory, PointStatus

if TYPE_CHECKING:
    from app.models.point_photo import PointPhoto


class AssemblyPoint(Base):
    """Titik kumpul evakuasi.

    Status default untuk setiap titik baru selalu `community` (usulan komunitas).
    Kapasitas per status dipisahkan secara eksplisit melalui indeks `(status, capacity)`
    serta view agregasi `v_assembly_point_capacity_by_status`.
    """

    __tablename__ = "assembly_points"
    __table_args__ = (
        CheckConstraint("capacity >= 0", name="capacity_non_negative"),
        CheckConstraint(
            "(status <> 'verified_volunteer') OR "
            "(verified_by IS NOT NULL AND verified_at IS NOT NULL)",
            name="verified_requires_metadata",
        ),
        Index("ix_assembly_points_status_capacity", "status", "capacity"),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    name: Mapped[str] = mapped_column(String(160), nullable=False)
    description: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[PointStatus] = mapped_column(
        Enum(PointStatus, name="point_status_enum", values_callable=lambda e: [m.value for m in e]),
        nullable=False,
        default=PointStatus.COMMUNITY,
        server_default=PointStatus.COMMUNITY.value,
        index=True,
    )
    category: Mapped[PointCategory] = mapped_column(
        Enum(
            PointCategory,
            name="point_category_enum",
            values_callable=lambda e: [m.value for m in e],
        ),
        nullable=False,
        default=PointCategory.LAINNYA,
        server_default=PointCategory.LAINNYA.value,
    )
    capacity: Mapped[int] = mapped_column(Integer, nullable=False, default=0, server_default="0")
    has_water: Mapped[bool] = mapped_column(
        Boolean, nullable=False, default=False, server_default="false"
    )
    has_sanitation: Mapped[bool] = mapped_column(
        Boolean, nullable=False, default=False, server_default="false"
    )
    is_disability_accessible: Mapped[bool] = mapped_column(
        Boolean, nullable=False, default=False, server_default="false"
    )
    address: Mapped[str | None] = mapped_column(String(300), nullable=True)
    region_code: Mapped[str | None] = mapped_column(String(32), nullable=True, index=True)
    region_name: Mapped[str | None] = mapped_column(String(160), nullable=True)
    location: Mapped[Any] = mapped_column(
        Geography(geometry_type="POINT", srid=4326, spatial_index=True),
        nullable=False,
    )
    created_by: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="SET NULL"),
        nullable=True,
    )
    verified_by: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="SET NULL"),
        nullable=True,
    )
    verified_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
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

    photos: Mapped[list["PointPhoto"]] = relationship(
        back_populates="assembly_point",
        cascade="all, delete-orphan",
    )
