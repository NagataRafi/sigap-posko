"""Model tabel magma_sync_log untuk audit sinkronisasi data MAGMA."""

import uuid
from datetime import datetime

from sqlalchemy import DateTime, Enum, Integer, String, Text, func
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base
from app.models.enums import MagmaFreshness, MagmaMode


class MagmaSyncLog(Base):
    __tablename__ = "magma_sync_log"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    mode: Mapped[MagmaMode] = mapped_column(
        Enum(MagmaMode, name="magma_mode_enum", values_callable=lambda e: [m.value for m in e]),
        nullable=False,
        default=MagmaMode.MOCK,
        server_default=MagmaMode.MOCK.value,
    )
    endpoint: Mapped[str] = mapped_column(String(200), nullable=False)
    status_code: Mapped[int] = mapped_column(Integer, nullable=False)
    freshness: Mapped[MagmaFreshness] = mapped_column(
        Enum(
            MagmaFreshness,
            name="magma_freshness_enum",
            values_callable=lambda e: [m.value for m in e],
        ),
        nullable=False,
    )
    item_count: Mapped[int] = mapped_column(Integer, nullable=False, default=0, server_default="0")
    error_message: Mapped[str | None] = mapped_column(Text, nullable=True)
    synced_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        index=True,
    )
