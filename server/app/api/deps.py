"""Dependency FastAPI untuk autentikasi JWT, otorisasi peran/wilayah, rate limit, dan MAGMA."""

import uuid
from collections.abc import AsyncGenerator, Callable
from dataclasses import dataclass
from functools import lru_cache

import jwt
from fastapi import Depends, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import Settings, get_settings
from app.core.errors import AppError
from app.core.security import decode_access_token
from app.db.session import AsyncSessionLocal
from app.models.enums import UserRole
from app.schemas.auth import ValidatorScopeItem
from app.services.endpoint_rate_limiter import EndpointRateLimitPolicy
from app.services.magma_client import MagmaClient, build_magma_client
from app.services.rate_limiter import RateLimitExceededError

bearer_scheme = HTTPBearer(auto_error=False)

DEMO_VALIDATOR_ID = uuid.UUID("11111111-1111-4111-8111-111111111102")
DEMO_SLEMAN_SCOPE = ValidatorScopeItem(
    region_code="34.04",
    region_name="Kabupaten Sleman, DI Yogyakarta",
)

# Cakupan wilayah stub untuk validator demo (admin bebas lintas wilayah)
_STUB_VALIDATOR_SCOPES: dict[uuid.UUID, tuple[ValidatorScopeItem, ...]] = {
    DEMO_VALIDATOR_ID: (DEMO_SLEMAN_SCOPE,),
}


@dataclass(frozen=True)
class AuthenticatedUser:
    id: uuid.UUID
    email: str
    full_name: str
    role: UserRole


def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    settings: Settings = Depends(get_settings),
) -> AuthenticatedUser:
    """Memvalidasi Bearer JWT dan mengembalikan identitas pengguna."""
    if credentials is None or not credentials.credentials:
        raise AppError(
            status_code=status.HTTP_401_UNAUTHORIZED,
            code="UNAUTHORIZED",
            message="Token autentikasi Bearer diperlukan.",
        )

    try:
        payload = decode_access_token(credentials.credentials, settings=settings)
        user_id = uuid.UUID(str(payload["sub"]))
        role = UserRole(str(payload["role"]))
        email = str(payload["email"])
        full_name = str(payload.get("full_name", "Pengguna"))
    except (jwt.PyJWTError, KeyError, ValueError) as exc:
        raise AppError(
            status_code=status.HTTP_401_UNAUTHORIZED,
            code="INVALID_TOKEN",
            message="Token autentikasi tidak valid atau telah kedaluwarsa.",
        ) from exc

    return AuthenticatedUser(id=user_id, email=email, full_name=full_name, role=role)


def require_roles(*allowed_roles: UserRole) -> Callable[..., AuthenticatedUser]:
    """Memastikan pengguna memiliki salah satu peran yang diizinkan."""

    def _checker(user: AuthenticatedUser = Depends(get_current_user)) -> AuthenticatedUser:
        if user.role not in allowed_roles:
            allowed_text = ", ".join(r.value for r in allowed_roles)
            raise AppError(
                status_code=status.HTTP_403_FORBIDDEN,
                code="FORBIDDEN",
                message=f"Akses ditolak. Endpoint ini memerlukan peran: {allowed_text}.",
            )
        return user

    return _checker


def get_validator_scopes(user: AuthenticatedUser) -> list[ValidatorScopeItem]:
    """Mengembalikan daftar wilayah kewenangan validator (stub)."""
    if user.role != UserRole.VALIDATOR:
        return []
    return list(_STUB_VALIDATOR_SCOPES.get(user.id, ()))


def assert_validator_region_scope(user: AuthenticatedUser, region_code: str | None) -> None:
    """Memastikan validator hanya memproses titik di dalam wilayahnya; admin bebas."""
    if user.role == UserRole.ADMIN:
        return

    allowed_codes = {scope.region_code for scope in get_validator_scopes(user)}
    if not region_code or region_code not in allowed_codes:
        raise AppError(
            status_code=status.HTTP_403_FORBIDDEN,
            code="OUT_OF_REGION_SCOPE",
            message=(
                "Akses ditolak. Titik kumpul berada di luar cakupan wilayah validator Anda "
                f"(region_code='{region_code or 'tidak_diketahui'}')."
            ),
        )


def get_client_ip(request: Request) -> str:
    """Mengambil alamat IP klien secara aman untuk kunci pembatas laju."""
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        first_ip = forwarded.split(",")[0].strip()
        if first_ip:
            return first_ip
    if request.client and request.client.host:
        return request.client.host
    return "unknown"


@lru_cache
def _cached_magma_client() -> MagmaClient:
    return build_magma_client(get_settings())


def get_magma_client() -> MagmaClient:
    """Menyediakan instance singleton MagmaClient sesuai env MAGMA_MODE."""
    return _cached_magma_client()


@lru_cache
def get_endpoint_rate_limiter() -> EndpointRateLimitPolicy:
    """Menyediakan singleton EndpointRateLimitPolicy untuk pembatasan per IP/akun."""
    return EndpointRateLimitPolicy()


def raise_if_rate_limited(check_fn: Callable[[], None]) -> None:
    """Menjalankan pemeriksaan rate limit dan memetakan pelanggaran menjadi HTTP 429."""
    try:
        check_fn()
    except RateLimitExceededError as exc:
        raise AppError(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            code="RATE_LIMITED",
            message=str(exc),
        ) from exc


async def get_optional_db_session(
    settings: Settings = Depends(get_settings),
) -> AsyncGenerator[AsyncSession | None, None]:
    """Menyediakan AsyncSession PostgreSQL pada mode non-test, atau None saat app_env=test."""
    if settings.app_env == "test":
        yield None
        return
    async with AsyncSessionLocal() as session:
        yield session
