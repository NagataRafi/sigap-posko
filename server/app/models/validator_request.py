"""Model tabel validator_requests (pengajuan peran validator oleh warga)."""

import uuid
from datetime import datetime

from sqlalchemy import CheckConstraint, DateTime, Enum, ForeignKey, String, Text, func
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base
from app.models.enums import ValidatorRequestStatus


class ValidatorRequest(Base):
    """Pengajuan warga menjadi validator relawan pada suatu wilayah dengan bukti dokumen."""

    __tablename__ = "validator_requests"
    __table_args__ = (
        CheckConstraint(
            "(status <> 'rejected') OR "
            "(rejection_reason IS NOT NULL AND length(trim(rejection_reason)) > 0)",
            name="reject_validator_request_requires_reason",
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    region_code: Mapped[str] = mapped_column(String(32), nullable=False, index=True)
    region_name: Mapped[str] = mapped_column(String(160), nullable=False)
    organization: Mapped[str] = mapped_column(String(160), nullable=False)
    document_proof_url: Mapped[str] = mapped_column(String(500), nullable=False)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    status: Mapped[ValidatorRequestStatus] = mapped_column(
        Enum(
            ValidatorRequestStatus,
            name="validator_request_status_enum",
            values_callable=lambda e: [m.value for m in e],
        ),
        nullable=False,
        default=ValidatorRequestStatus.PENDING,
        server_default=ValidatorRequestStatus.PENDING.value,
        index=True,
    )
    reviewed_by: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="SET NULL"),
        nullable=True,
    )
    reviewed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    rejection_reason: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        server_default=func.now(),
        index=True,
    )
