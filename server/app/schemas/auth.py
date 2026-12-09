"""Skema autentikasi, profil pengguna, dan pengajuan peran validator."""

import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field

from app.models.enums import UserRole, ValidatorRequestStatus


class ValidatorScopeItem(BaseModel):
    region_code: str = Field(..., min_length=2, max_length=32)
    region_name: str = Field(..., min_length=2, max_length=160)


class RegisterRequest(BaseModel):
    """Registrasi publik hanya membuat akun berperan `warga`.

    Field tambahan (termasuk `role`) ditolak dengan HTTP 422.
    """

    model_config = ConfigDict(extra="forbid")

    email: EmailStr
    password: str = Field(..., min_length=8, max_length=128)
    full_name: str = Field(..., min_length=2, max_length=120)


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(..., min_length=1)


class UserProfile(BaseModel):
    id: uuid.UUID
    email: EmailStr
    full_name: str
    role: UserRole
    is_active: bool = True
    scopes: list[ValidatorScopeItem] = Field(default_factory=list)
    created_at: datetime


class AuthTokenResponse(BaseModel):
    access_token: str
    token_type: Literal["bearer"] = "bearer"
    expires_in: int
    user: UserProfile


class ValidatorRequestCreate(BaseModel):
    region_code: str = Field(..., min_length=2, max_length=32)
    region_name: str = Field(..., min_length=2, max_length=160)
    organization: str = Field(..., min_length=2, max_length=160)
    document_proof_url: str = Field(..., min_length=5, max_length=500)
    notes: str | None = Field(default=None, max_length=500)


class ValidatorRequestResponse(BaseModel):
    id: uuid.UUID
    user_id: uuid.UUID
    region_code: str
    region_name: str
    organization: str
    document_proof_url: str
    notes: str | None = None
    status: ValidatorRequestStatus
    reviewed_by: uuid.UUID | None = None
    reviewed_at: datetime | None = None
    rejection_reason: str | None = None
    created_at: datetime


class ValidatorRequestListResponse(BaseModel):
    items: list[ValidatorRequestResponse]


class AdminValidatorRequestApproveRequest(BaseModel):
    notes: str | None = Field(default=None, max_length=500)


class AdminValidatorRequestRejectRequest(BaseModel):
    reason: str = Field(..., min_length=5, max_length=500)
