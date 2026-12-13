"""Endpoint autentikasi (/auth/register, /auth/login, /auth/me, /auth/validator-requests)."""

import uuid
from datetime import UTC, datetime

from fastapi import APIRouter, Depends, Request, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import (
    AuthenticatedUser,
    get_client_ip,
    get_current_user,
    get_endpoint_rate_limiter,
    get_optional_db_session,
    get_validator_scopes,
    raise_if_rate_limited,
    require_roles,
)
from app.core.config import Settings, get_settings
from app.core.errors import AppError
from app.core.security import create_access_token, hash_password, verify_password
from app.models.enums import UserRole, ValidatorRequestStatus
from app.models.user import User
from app.models.validator_request import ValidatorRequest
from app.models.validator_scope import ValidatorScope
from app.schemas.auth import (
    AuthTokenResponse,
    LoginRequest,
    RegisterRequest,
    UserProfile,
    ValidatorRequestCreate,
    ValidatorRequestResponse,
    ValidatorScopeItem,
)
from app.services.endpoint_rate_limiter import EndpointRateLimitPolicy

router = APIRouter(prefix="/auth", tags=["Auth"])
_require_warga = require_roles(UserRole.WARGA)

# Data demo stub agar kontrak dapat diuji pada app_env=test tanpa DB
_STUB_DEMO_ACCOUNTS: dict[str, tuple[uuid.UUID, str, UserRole]] = {
    "warga@sigap-posko.org": (
        uuid.UUID("11111111-1111-4111-8111-111111111101"),
        "Warga Pakem (Demo)",
        UserRole.WARGA,
    ),
    "validator@sigap-posko.org": (
        uuid.UUID("11111111-1111-4111-8111-111111111102"),
        "Relawan Validator Sleman (Demo)",
        UserRole.VALIDATOR,
    ),
    "admin@sigap-posko.org": (
        uuid.UUID("11111111-1111-4111-8111-111111111103"),
        "Admin Posko (Demo)",
        UserRole.ADMIN,
    ),
}


async def _load_user_scopes_from_db(
    session: AsyncSession, user_id: uuid.UUID, role: UserRole
) -> list[ValidatorScopeItem]:
    if role != UserRole.VALIDATOR:
        return []
    rows = (
        await session.scalars(select(ValidatorScope).where(ValidatorScope.user_id == user_id))
    ).all()
    return [ValidatorScopeItem(region_code=r.region_code, region_name=r.region_name) for r in rows]


@router.post(
    "/register",
    response_model=AuthTokenResponse,
    status_code=status.HTTP_201_CREATED,
    operation_id="registerUser",
)
async def register_user(
    payload: RegisterRequest,
    request: Request,
    settings: Settings = Depends(get_settings),
    rate_limiter: EndpointRateLimitPolicy = Depends(get_endpoint_rate_limiter),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> AuthTokenResponse:
    """Registrasi publik. Selalu membuat peran `warga` (dibatasi per IP)."""
    client_ip = get_client_ip(request)
    raise_if_rate_limited(lambda: rate_limiter.check_register(client_ip=client_ip))

    email_lower = str(payload.email).lower()
    assigned_role = UserRole.WARGA

    if session is not None:
        existing = await session.scalar(select(User).where(User.email == email_lower))
        if existing is not None:
            raise AppError(
                status_code=status.HTTP_409_CONFLICT,
                code="EMAIL_ALREADY_REGISTERED",
                message=f"Email '{email_lower}' sudah terdaftar.",
            )
        new_user = User(
            id=uuid.uuid4(),
            email=email_lower,
            password_hash=hash_password(payload.password),
            full_name=payload.full_name,
            role=assigned_role,
            is_active=True,
        )
        session.add(new_user)
        await session.commit()
        await session.refresh(new_user)
        user_id = new_user.id
        created_at = new_user.created_at
    else:
        user_id = uuid.uuid4()
        created_at = datetime.now(UTC)

    token, expires_in = create_access_token(
        subject=str(user_id),
        role=assigned_role.value,
        email=email_lower,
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
            role=assigned_role,
            is_active=True,
            scopes=[],
            created_at=created_at,
        ),
    )


@router.post("/login", response_model=AuthTokenResponse, operation_id="loginUser")
async def login_user(
    payload: LoginRequest,
    request: Request,
    settings: Settings = Depends(get_settings),
    rate_limiter: EndpointRateLimitPolicy = Depends(get_endpoint_rate_limiter),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> AuthTokenResponse:
    """Login pengguna (dibatasi per IP dan akun)."""
    client_ip = get_client_ip(request)
    email_lower = str(payload.email).lower()
    raise_if_rate_limited(
        lambda: rate_limiter.check_login(client_ip=client_ip, account_key=email_lower)
    )

    if session is not None:
        db_user = await session.scalar(select(User).where(User.email == email_lower))
        if (
            db_user is None
            or not db_user.is_active
            or not verify_password(payload.password, db_user.password_hash)
        ):
            raise AppError(
                status_code=status.HTTP_401_UNAUTHORIZED,
                code="INVALID_CREDENTIALS",
                message="Email atau kata sandi tidak valid.",
            )
        user_id = db_user.id
        full_name = db_user.full_name
        role = db_user.role
        created_at = db_user.created_at
        scopes = await _load_user_scopes_from_db(session, user_id, role)
    else:
        account = _STUB_DEMO_ACCOUNTS.get(email_lower)
        if account is None:
            raise AppError(
                status_code=status.HTTP_401_UNAUTHORIZED,
                code="INVALID_CREDENTIALS",
                message="Email atau kata sandi tidak valid (mode stub kerangka).",
            )
        user_id, full_name, role = account
        auth_user = AuthenticatedUser(id=user_id, email=email_lower, full_name=full_name, role=role)
        created_at = datetime.now(UTC)
        scopes = get_validator_scopes(auth_user)

    token, expires_in = create_access_token(
        subject=str(user_id),
        role=role.value,
        email=email_lower,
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
            scopes=scopes,
            created_at=created_at,
        ),
    )


@router.get("/me", response_model=UserProfile, operation_id="getCurrentUser")
async def get_me(
    user: AuthenticatedUser = Depends(get_current_user),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> UserProfile:
    """Mengembalikan profil pengguna dari klaim JWT aktif beserta cakupan wilayah."""
    if session is not None:
        db_user = await session.scalar(select(User).where(User.id == user.id))
        if db_user is not None:
            scopes = await _load_user_scopes_from_db(session, db_user.id, db_user.role)
            return UserProfile(
                id=db_user.id,
                email=db_user.email,
                full_name=db_user.full_name,
                role=db_user.role,
                is_active=db_user.is_active,
                scopes=scopes,
                created_at=db_user.created_at,
            )

    return UserProfile(
        id=user.id,
        email=user.email,
        full_name=user.full_name,
        role=user.role,
        is_active=True,
        scopes=get_validator_scopes(user),
        created_at=datetime.now(UTC),
    )


@router.post(
    "/validator-requests",
    response_model=ValidatorRequestResponse,
    status_code=status.HTTP_201_CREATED,
    operation_id="createValidatorRequest",
)
async def create_validator_request(
    payload: ValidatorRequestCreate,
    user: AuthenticatedUser = Depends(_require_warga),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> ValidatorRequestResponse:
    """Pengajuan peran validator oleh akun `warga` beserta bukti dokumen."""
    if session is not None:
        req = ValidatorRequest(
            id=uuid.uuid4(),
            user_id=user.id,
            region_code=payload.region_code,
            region_name=payload.region_name,
            organization=payload.organization,
            document_proof_url=payload.document_proof_url,
            notes=payload.notes,
            status=ValidatorRequestStatus.PENDING,
        )
        session.add(req)
        await session.commit()
        await session.refresh(req)
        return ValidatorRequestResponse(
            id=req.id,
            user_id=req.user_id,
            region_code=req.region_code,
            region_name=req.region_name,
            organization=req.organization,
            document_proof_url=req.document_proof_url,
            notes=req.notes,
            status=req.status,
            reviewed_by=req.reviewed_by,
            reviewed_at=req.reviewed_at,
            rejection_reason=req.rejection_reason,
            created_at=req.created_at,
        )

    return ValidatorRequestResponse(
        id=uuid.uuid4(),
        user_id=user.id,
        region_code=payload.region_code,
        region_name=payload.region_name,
        organization=payload.organization,
        document_proof_url=payload.document_proof_url,
        notes=payload.notes,
        status=ValidatorRequestStatus.PENDING,
        reviewed_by=None,
        reviewed_at=None,
        rejection_reason=None,
        created_at=datetime.now(UTC),
    )
