"""Utilitas keamanan: hashing kata sandi (Argon2) dan pembuatan/verifikasi JWT."""

from datetime import UTC, datetime, timedelta
from typing import Any

import jwt
from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError

from app.core.config import Settings, get_settings

_password_hasher = PasswordHasher()


def hash_password(plain_password: str) -> str:
    """Menghasilkan hash Argon2id dari kata sandi polos."""
    return _password_hasher.hash(plain_password)


def verify_password(plain_password: str, password_hash: str) -> bool:
    """Memverifikasi kata sandi polos terhadap hash Argon2id."""
    try:
        return _password_hasher.verify(password_hash, plain_password)
    except VerifyMismatchError:
        return False


def create_access_token(
    subject: str,
    role: str,
    email: str,
    full_name: str,
    settings: Settings | None = None,
) -> tuple[str, int]:
    """Membuat JWT akses dan mengembalikan (token, expires_in_seconds)."""
    cfg = settings or get_settings()
    expires_seconds = cfg.jwt_expire_minutes * 60
    now = datetime.now(UTC)
    payload: dict[str, Any] = {
        "sub": subject,
        "role": role,
        "email": email,
        "full_name": full_name,
        "iat": int(now.timestamp()),
        "exp": int((now + timedelta(seconds=expires_seconds)).timestamp()),
    }
    token = jwt.encode(
        payload,
        cfg.jwt_secret_key.get_secret_value(),
        algorithm=cfg.jwt_algorithm,
    )
    return token, expires_seconds


def decode_access_token(token: str, settings: Settings | None = None) -> dict[str, Any]:
    """Mendekode dan memvalidasi JWT akses."""
    cfg = settings or get_settings()
    return jwt.decode(
        token,
        cfg.jwt_secret_key.get_secret_value(),
        algorithms=[cfg.jwt_algorithm],
    )
