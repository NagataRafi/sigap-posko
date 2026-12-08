"""Stub endpoint autentikasi (/auth/register, /auth/login, /auth/me)."""

import uuid
from datetime import UTC, datetime

from fastapi import APIRouter, Depends, status

from app.api.deps import AuthenticatedUser, get_current_user
from app.core.config import Settings, get_settings
from app.core.errors import AppError
from app.core.security import create_access_token
from app.models.enums import UserRole
from app.schemas.auth import AuthTokenResponse, LoginRequest, RegisterRequest, UserProfile

router = APIRouter(prefix="/auth", tags=["Auth"])

# Data demo stub agar kontrak dapat langsung diuji sebelum logika DB inti dikerjakan
_STUB_DEMO_ACCOUNTS: dict[str, tuple[uuid.UUID, str, UserRole]] = {
    "warga@sigap-posko.local": (
        uuid.UUID("11111111-1111-4111-8111-111111111101"),
        "Warga Pakem (Demo)",
        UserRole.WARGA,
    ),
    "validator@sigap-posko.local": (
        uuid.UUID("11111111-1111-4111-8111-111111111102"),
        "Relawan Validator Sleman (Demo)",
        UserRole.VALIDATOR,
    ),
    "admin@sigap-posko.local": (
        uuid.UUID("11111111-1111-4111-8111-111111111103"),
        "Admin Posko (Demo)",
        UserRole.ADMIN,
    ),
}


@router.post(
    "/register",
    response_model=AuthTokenResponse,
    status_code=status.HTTP_201_CREATED,
    operation_id="registerUser",
)
async def register_user(
    payload: RegisterRequest,
    settings: Settings = Depends(get_settings),
) -> AuthTokenResponse:
    """Stub registrasi pengguna. Logika persistensi DB dikerjakan di fitur auth."""
    user_id = uuid.uuid4()
    now = datetime.now(UTC)
    token, expires_in = create_access_token(
        subject=str(user_id),
        role=payload.role.value,
        email=str(payload.email),
        full_name=payload.full_name,
        settings=settings,
    )
    return AuthTokenResponse(
        access_token=token,
        expires_in=expires_in,
        user=UserProfile(
            id=user_id,
            email=payload.email,
            full_name=payload.full_name,
            role=payload.role,
            is_active=True,
            created_at=now,
        ),
    )


@router.post("/login", response_model=AuthTokenResponse, operation_id="loginUser")
async def login_user(
    payload: LoginRequest,
    settings: Settings = Depends(get_settings),
) -> AuthTokenResponse:
    """Stub login untuk akun demo kerangka."""
    account = _STUB_DEMO_ACCOUNTS.get(str(payload.email).lower())
    if account is None:
        raise AppError(
            status_code=status.HTTP_401_UNAUTHORIZED,
            code="INVALID_CREDENTIALS",
            message="Email atau kata sandi tidak valid (mode stub kerangka).",
        )

    user_id, full_name, role = account
    now = datetime.now(UTC)
    token, expires_in = create_access_token(
        subject=str(user_id),
        role=role.value,
        email=str(payload.email).lower(),
        full_name=full_name,
        settings=settings,
    )
    return AuthTokenResponse(
        access_token=token,
        expires_in=expires_in,
        user=UserProfile(
            id=user_id,
            email=payload.email,
            full_name=full_name,
            role=role,
            is_active=True,
            created_at=now,
        ),
    )


@router.get("/me", response_model=UserProfile, operation_id="getCurrentUser")
async def get_me(user: AuthenticatedUser = Depends(get_current_user)) -> UserProfile:
    """Mengembalikan profil pengguna dari klaim JWT aktif."""
    return UserProfile(
        id=user.id,
        email=user.email,
        full_name=user.full_name,
        role=user.role,
        is_active=True,
        created_at=datetime.now(UTC),
    )
