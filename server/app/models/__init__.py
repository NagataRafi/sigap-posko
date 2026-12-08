"""Ekspor seluruh model SQLAlchemy agar terdeteksi oleh Alembic."""

from app.models.assembly_point import AssemblyPoint
from app.models.enums import (
    MagmaFreshness,
    MagmaMode,
    PointCategory,
    PointStatus,
    StockStatus,
    UserRole,
    ValidationAction,
)
from app.models.magma_sync_log import MagmaSyncLog
from app.models.point_photo import PointPhoto
from app.models.posko import Posko, PoskoLogistic, PoskoShift
from app.models.user import User
from app.models.validation_log import ValidationLog

__all__ = [
    "AssemblyPoint",
    "MagmaFreshness",
    "MagmaMode",
    "MagmaSyncLog",
    "PointCategory",
    "PointPhoto",
    "PointStatus",
    "Posko",
    "PoskoLogistic",
    "PoskoShift",
    "StockStatus",
    "User",
    "UserRole",
    "ValidationAction",
    "ValidationLog",
]
