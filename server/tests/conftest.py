"""Fixture pytest bersama untuk pengujian FastAPI."""

import pytest
from app.core.config import Settings
from app.core.security import create_access_token
from app.main import create_app
from fastapi.testclient import TestClient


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


def make_auth_header(role: str, settings: Settings | None = None) -> dict[str, str]:
    token, _ = create_access_token(
        subject="11111111-1111-4111-8111-111111111101",
        role=role,
        email=f"{role}@sigap-posko.local",
        full_name=f"Demo {role}",
        settings=settings,
    )
    return {"Authorization": f"Bearer {token}"}
