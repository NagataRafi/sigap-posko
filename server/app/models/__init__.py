"""Ekspor seluruh model SQLAlchemy agar terdeteksi oleh Alembic."""

from app.models.assembly_point import AssemblyPoint
from app.models.enums import (
    MagmaFreshness,
    MagmaMode,
    PointCategory,
    PointReportStatus,
    PointReportType,
    PointStatus,
    StockStatus,
    UserRole,
    ValidationAction,
    ValidatorRequestStatus,
)
from app.models.magma_sync_log import MagmaSyncLog
from app.models.point_photo import PointPhoto
from app.models.point_report import PointReport
from app.models.posko import Posko, PoskoLogistic, PoskoShift
from app.models.user import User
from app.models.validation_log import ValidationLog
from app.models.validator_request import ValidatorRequest
from app.models.validator_scope import ValidatorScope

__all__ = [
    "AssemblyPoint",
    "MagmaFreshness",
    "MagmaMode",
    "MagmaSyncLog",
    "PointCategory",
    "PointPhoto",
    "PointReport",
    "PointReportStatus",
    "PointReportType",
    "PointStatus",
    "Posko",
    "PoskoLogistic",
    "PoskoShift",
    "StockStatus",
    "User",
    "UserRole",
    "ValidationAction",
    "ValidationLog",
    "ValidatorRequest",
    "ValidatorRequestStatus",
    "ValidatorScope",
]
