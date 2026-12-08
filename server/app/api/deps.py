"""Dependency FastAPI untuk autentikasi JWT, otorisasi peran, dan klien MAGMA."""

import uuid
from collections.abc import Callable
from dataclasses import dataclass
from functools import lru_cache

import jwt
from fastapi import Depends, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.core.config import Settings, get_settings
from app.core.errors import AppError
from app.core.security import decode_access_token
from app.models.enums import UserRole
from app.services.magma_client import MagmaClient, build_magma_client

bearer_scheme = HTTPBearer(auto_error=False)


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


@lru_cache
def _cached_magma_client() -> MagmaClient:
    return build_magma_client(get_settings())


def get_magma_client() -> MagmaClient:
    """Menyediakan instance singleton MagmaClient sesuai env MAGMA_MODE."""
    return _cached_magma_client()
