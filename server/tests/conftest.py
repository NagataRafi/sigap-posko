"""Fixture pytest bersama untuk pengujian FastAPI."""

from collections.abc import Iterator

import pytest
from app.api.deps import get_endpoint_rate_limiter
from app.core.config import Settings
from app.core.security import create_access_token
from app.main import create_app
from fastapi.testclient import TestClient

_ROLE_SUBJECTS: dict[str, str] = {
    "warga": "11111111-1111-4111-8111-111111111101",
    "validator": "11111111-1111-4111-8111-111111111102",
    "admin": "11111111-1111-4111-8111-111111111103",
}


@pytest.fixture(autouse=True)
def reset_endpoint_rate_limiter() -> Iterator[None]:
    """Memastikan bucket pembatas laju endpoint bersih sebelum dan sesudah tiap tes."""
    limiter = get_endpoint_rate_limiter()
    limiter.reset()
    yield
    limiter.reset()


@pytest.fixture()
def test_settings() -> Settings:
    return Settings(
        app_env="test",
        magma_mode="mock",
        cors_origins="http://localhost:3000,https://demo.sigap-posko.local",
        upload_max_bytes=100_000,
        upload_max_dimension=512,
    )


@pytest.fixture()
def client(test_settings: Settings) -> TestClient:
    app = create_app(settings=test_settings)
    return TestClient(app)


def make_auth_header(
    role: str,
    settings: Settings | None = None,
    *,
    subject: str | None = None,
) -> dict[str, str]:
    token, _ = create_access_token(
        subject=subject or _ROLE_SUBJECTS.get(role, _ROLE_SUBJECTS["warga"]),
        role=role,
        email=f"{role}@sigap-posko.org",
        full_name=f"Demo {role}",
        settings=settings,
    )
    return {"Authorization": f"Bearer {token}"}
