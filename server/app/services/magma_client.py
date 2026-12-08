"""Antarmuka MagmaClient, implementasi MockMagmaClient, dan stub RealMagmaClient."""

from abc import ABC, abstractmethod
from datetime import UTC, datetime

from app.core.config import Settings, get_settings
from app.models.enums import MagmaFreshness, MagmaMode
from app.schemas.common import Coordinates
from app.schemas.magma import (
    MAGMA_DISCLAIMER,
    MAGMA_SOURCE_NAME,
    MagmaStatusItem,
    MagmaStatusListResponse,
)
from app.services.cache import TTLCache
from app.services.rate_limiter import MagmaRatePolicy, RateLimitExceededError


class MagmaClient(ABC):
    """Antarmuka klien data MAGMA Indonesia (PVMBG)."""

    @abstractmethod
    async def fetch_status(
        self,
        *,
        hazard_type: str | None = None,
        region: str | None = None,
    ) -> MagmaStatusListResponse:
        """Mengembalikan daftar status aktivitas geologi verbatim."""


class MockMagmaClient(MagmaClient):
    """Klien contoh (offline/mock) dengan data berlabel eksplisit DATA CONTOH.

    Tidak melakukan panggilan jaringan ke MAGMA. Memanfaatkan lapisan TTLCache
    dan MagmaRatePolicy agar perilaku freshness (`fresh` | `cache` | `stale`)
    dapat diuji sejak tahap kerangka.
    """

    SAMPLE_LABEL = "DATA CONTOH — bukan data live MAGMA Indonesia"

    def __init__(
        self,
        *,
        cache: TTLCache[list[MagmaStatusItem]] | None = None,
        rate_policy: MagmaRatePolicy | None = None,
        cache_ttl_seconds: float = 60.0,
        stale_max_age_seconds: float = 86400.0,
    ) -> None:
        self._cache = cache or TTLCache(
            default_ttl_seconds=cache_ttl_seconds,
            default_stale_max_age_seconds=stale_max_age_seconds,
        )
        self._rate_policy = rate_policy or MagmaRatePolicy()

    def _build_sample_items(self, fetched_at: datetime) -> list[MagmaStatusItem]:
        """Menghasilkan item contoh dengan teks status apa adanya (tanpa skala sendiri)."""
        return [
            MagmaStatusItem(
                id="sample-merapi-001",
                source=MAGMA_SOURCE_NAME,
                issued_at=datetime(2026, 12, 8, 8, 0, tzinfo=UTC),
                fetched_at=fetched_at,
                freshness=MagmaFreshness.FRESH,
                raw_text=(
                    "[DATA CONTOH] Gunung Api Merapi — Tingkat Aktivitas: Level III (Siaga). "
                    "Rekomendasi mengacu pada pengumuman resmi PVMBG."
                ),
                name="Gunung Merapi",
                hazard_type="gunung_api",
                region="DI Yogyakarta / Jawa Tengah",
                coordinates=Coordinates(lat=-7.5407, lng=110.4457),
                is_sample=True,
                sample_label=self.SAMPLE_LABEL,
            ),
            MagmaStatusItem(
                id="sample-sleman-gt-002",
                source=MAGMA_SOURCE_NAME,
                issued_at=datetime(2026, 12, 8, 7, 30, tzinfo=UTC),
                fetched_at=fetched_at,
                freshness=MagmaFreshness.FRESH,
                raw_text=(
                    "[DATA CONTOH] Informasi Gerakan Tanah wilayah lereng selatan — "
                    "teks sumber ditampilkan apa adanya tanpa skala atau interpretasi mandiri."
                ),
                name="Pakem, Kabupaten Sleman",
                hazard_type="gerakan_tanah",
                region="DI Yogyakarta",
                coordinates=Coordinates(lat=-7.665, lng=110.42),
                is_sample=True,
                sample_label=self.SAMPLE_LABEL,
            ),
        ]

    async def fetch_status(
        self,
        *,
        hazard_type: str | None = None,
        region: str | None = None,
    ) -> MagmaStatusListResponse:
        cache_key = "magma_status_all"
        now = datetime.now(UTC)
        cached = self._cache.get(cache_key)

        if cached is not None:
            items = [
                item.model_copy(update={"freshness": MagmaFreshness.CACHE}) for item in cached.value
            ]
        else:
            try:
                self._rate_policy.acquire_data_fetch_slot()
                items = self._build_sample_items(fetched_at=now)
                self._cache.set(cache_key, items)
            except RateLimitExceededError:
                stale = self._cache.get(cache_key, allow_stale=True)
                if stale is None:
                    raise
                items = [
                    item.model_copy(update={"freshness": MagmaFreshness.STALE})
                    for item in stale.value
                ]

        if hazard_type:
            target_type = hazard_type.strip().lower()
            items = [item for item in items if item.hazard_type.lower() == target_type]
        if region:
            target_region = region.strip().lower()
            items = [item for item in items if target_region in item.region.lower()]

        return MagmaStatusListResponse(
            mode=MagmaMode.MOCK,
            disclaimer=MAGMA_DISCLAIMER,
            fetched_at=now,
            items=items,
        )


class RealMagmaClient(MagmaClient):
    """Stub kosong untuk integrasi API resmi MAGMA Indonesia (PVMBG).

    Endpoint resmi, format autentikasi App ID / Secret Key, dan struktur payload
    belum diketahui pada tahap kerangka ini; akan diimplementasikan setelah
    technical briefing 10 Des 2026 dengan tetap membungkus:
    - `MagmaRatePolicy.get_or_refresh_token` (login maks 1x/jam, cache token di server)
    - `MagmaRatePolicy.acquire_data_fetch_slot` (jarak polling upstream >= 3 detik)
    - `TTLCache` untuk melayani pembacaan berulang dan fallback `stale`.
    """

    def __init__(
        self,
        *,
        base_url: str,
        app_id: str,
        secret_key: str,
        rate_policy: MagmaRatePolicy | None = None,
    ) -> None:
        self._base_url = base_url
        self._app_id = app_id
        self._secret_key = secret_key
        self._rate_policy = rate_policy or MagmaRatePolicy()

    async def fetch_status(
        self,
        *,
        hazard_type: str | None = None,
        region: str | None = None,
    ) -> MagmaStatusListResponse:
        raise NotImplementedError(
            "RealMagmaClient belum diimplementasikan: endpoint resmi MAGMA "
            "menunggu technical briefing 10 Des 2026."
        )


def build_magma_client(settings: Settings | None = None) -> MagmaClient:
    """Memilih MockMagmaClient atau RealMagmaClient berdasarkan env MAGMA_MODE."""
    cfg = settings or get_settings()
    rate_policy = MagmaRatePolicy(
        login_min_interval_seconds=float(cfg.magma_login_min_interval_seconds),
        token_ttl_seconds=float(cfg.magma_token_ttl_seconds),
        min_poll_interval_seconds=cfg.magma_min_poll_interval_seconds,
    )
    if cfg.magma_mode == "real":
        return RealMagmaClient(
            base_url=cfg.magma_base_url,
            app_id=cfg.magma_app_id.get_secret_value(),
            secret_key=cfg.magma_secret_key.get_secret_value(),
            rate_policy=rate_policy,
        )
    return MockMagmaClient(
        rate_policy=rate_policy,
        cache_ttl_seconds=float(cfg.magma_data_cache_ttl_seconds),
        stale_max_age_seconds=float(cfg.magma_stale_max_age_seconds),
    )
