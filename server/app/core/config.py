"""Konfigurasi aplikasi berbasis pydantic-settings."""

from functools import lru_cache
from typing import Literal

from pydantic import Field, SecretStr, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Pengaturan server SIGAP-Posko dari environment/.env."""

    model_config = SettingsConfigDict(
        env_file=(".env", "../.env"),
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    app_name: str = "sigap-posko-server"
    app_env: str = "development"
    app_version: str = "0.2.0-skeleton"
    log_level: str = "INFO"

    # CORS: daftar origin dipisahkan koma (mis. http://localhost:3000,https://app.example.org)
    cors_origins: str = "http://localhost:3000,http://localhost:8080,http://127.0.0.1:8080"

    # Database PostgreSQL + PostGIS (SQLAlchemy 2.0 async)
    database_url: str = (
        "postgresql+asyncpg://sigap:change_me_local_dev_only@localhost:5432/sigap_posko"
    )

    # JWT Auth
    jwt_secret_key: SecretStr = SecretStr("dev-only-insecure-secret-change-in-env-32bytes")
    jwt_algorithm: str = "HS256"
    jwt_expire_minutes: int = Field(default=60, ge=5, le=1440)

    # MAGMA Indonesia (PVMBG) — hanya di server, tidak pernah diekspos ke klien
    magma_mode: Literal["mock", "real", "snapshot"] = "mock"
    magma_base_url: str = ""
    magma_auth_path: str = "/api/login/stakeholder"
    magma_status_path: str = "/api/v2/volcano/var"
    magma_geoserver_url: str = ""
    magma_app_id: SecretStr = SecretStr("")
    magma_secret_key: SecretStr = SecretStr("")
    magma_token_store_path: str = "data/magma_token.json"
    magma_snapshot_path: str = "data/magma_snapshot.json"

    # Kebijakan batas frekuensi & cache MAGMA (aturan kompetisi)
    magma_token_ttl_seconds: int = Field(default=3600, ge=3600)
    magma_login_min_interval_seconds: int = Field(default=3600, ge=3600)
    magma_min_poll_interval_seconds: float = Field(default=3.0, ge=3.0)
    magma_data_cache_ttl_seconds: int = Field(default=60, ge=3)
    magma_layer_cache_ttl_seconds: int = Field(default=300, ge=10)
    magma_stale_max_age_seconds: int = Field(default=86400, ge=60)

    # Routing proxy (OSRM / ORS)
    routing_provider: Literal["osrm", "ors"] = "osrm"
    routing_base_url: str = "https://router.project-osrm.org"
    routing_api_key: SecretStr = SecretStr("")
    routing_cache_ttl_seconds: int = Field(default=300, ge=10)

    # Validasi unggahan foto
    upload_max_bytes: int = Field(default=5 * 1024 * 1024, ge=1024, le=20 * 1024 * 1024)
    upload_max_dimension: int = Field(default=1920, ge=256, le=4096)
    upload_dir: str = "uploads"

    @field_validator("cors_origins", mode="before")
    @classmethod
    def normalize_cors_origins(cls, value: str | list[str]) -> str:
        if isinstance(value, list):
            return ",".join(item.strip() for item in value if item.strip())
        return value

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]


@lru_cache
def get_settings() -> Settings:
    """Mengembalikan instance Settings yang di-cache."""
    return Settings()
