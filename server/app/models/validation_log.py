"""Model tabel validation_logs (jejak audit verifikasi relawan)."""

import uuid
from datetime import datetime
from typing import Any

from sqlalchemy import CheckConstraint, DateTime, Enum, ForeignKey, Text, func
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base
from app.models.enums import PointStatus, ValidationAction


class ValidationLog(Base):
    __tablename__ = "validation_logs"
    __table_args__ = (
        CheckConstraint(
            "(action <> 'reject') OR (reason IS NOT NULL AND length(trim(reason)) > 0)",
            name="reject_requires_reason",
        ),
        CheckConstraint(
            "(action <> 'approve') OR "
            "(checklist_snapshot IS NOT NULL AND jsonb_typeof(checklist_snapshot) = 'object')",
            name="approve_requires_checklist_snapshot",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    point_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("assembly_points.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    validator_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="SET NULL"),
        nullable=True,
        index=True,
    )
    action: Mapped[ValidationAction] = mapped_column(
        Enum(
            ValidationAction,
            name="validation_action_enum",
            values_callable=lambda e: [m.value for m in e],
        ),
        nullable=False,
    )
    previous_status: Mapped[PointStatus] = mapped_column(
        Enum(PointStatus, name="point_status_enum", values_callable=lambda e: [m.value for m in e]),
        nullable=False,
    )
    new_status: Mapped[PointStatus] = mapped_column(
        Enum(PointStatus, name="point_status_enum", values_callable=lambda e: [m.value for m in e]),
        nullable=False,
    )
    reason: Mapped[str | None] = mapped_column(Text, nullable=True)
    checklist_snapshot: Mapped[dict[str, Any] | None] = mapped_column(JSONB, nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        index=True,
    )
