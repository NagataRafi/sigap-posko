"""Enum domain yang digunakan pada model SQLAlchemy dan skema Pydantic."""

from enum import StrEnum


class UserRole(StrEnum):
    WARGA = "warga"
    VALIDATOR = "validator"
    ADMIN = "admin"


class PointStatus(StrEnum):
    COMMUNITY = "community"
    VERIFIED_VOLUNTEER = "verified_volunteer"
    REJECTED = "rejected"


class PointCategory(StrEnum):
    BALAI_DESA = "balai_desa"
    LAPANGAN = "lapangan"
    SEKOLAH = "sekolah"
    MASJID = "masjid"
    POSKO = "posko"
    LAINNYA = "lainnya"


class ValidationAction(StrEnum):
    APPROVE = "approve"
    REJECT = "reject"


class StockStatus(StrEnum):
    AMAN = "aman"
    MENIPIS = "menipis"
    HABIS = "habis"


class MagmaFreshness(StrEnum):
    FRESH = "fresh"
    CACHE = "cache"
    STALE = "stale"


class MagmaMode(StrEnum):
    MOCK = "mock"
    REAL = "real"
