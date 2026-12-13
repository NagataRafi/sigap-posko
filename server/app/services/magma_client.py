"""Antarmuka MagmaClient, implementasi MockMagmaClient, RealMagmaClient, dan layer pmbgi."""

import base64
import json
import logging
import re
from abc import ABC, abstractmethod
from datetime import UTC, datetime
from typing import Any, Literal

import httpx

from app.core.config import Settings, get_settings
from app.models.enums import MagmaFreshness, MagmaMode
from app.schemas.common import Coordinates
from app.schemas.magma import (
    MAGMA_DISCLAIMER,
    MAGMA_SOURCE_NAME,
    PMBGI_WORKSPACE,
    MagmaLayerInfo,
    MagmaLayerListResponse,
    MagmaStatusItem,
    MagmaStatusListResponse,
)
from app.services.cache import TTLCache
from app.services.magma_store import (
    MagmaSnapshotStore,
    MagmaTokenStore,
    StoredMagmaToken,
    parse_magma_expiry,
)
from app.services.rate_limiter import MagmaRatePolicy, RateLimitExceededError

logger = logging.getLogger(__name__)

PMBGI_STATIC_LAYERS: dict[str, tuple[str, str]] = {
    "KRB_GA_2023_KSP": ("Kawasan Rawan Bencana Gunungapi (KRB)", "gunung_api"),
    "ga_rek": ("Peta Zona Rekomendasi Gunungapi", "gunung_api"),
    "zkgt_indonesia": ("Zona Kerentanan Gerakan Tanah Indonesia", "gerakan_tanah"),
    "krb_gempa_bumi_indonesia": ("Kawasan Rawan Bencana Gempa Bumi Indonesia", "gempa_bumi"),
    "krb_tsunami_indonesia": ("Kawasan Rawan Bencana Tsunami Indonesia", "tsunami"),
    "peta_potensi_tsunami_indonesia": ("Peta Potensi Tsunami Indonesia", "tsunami"),
}

PRAKIRAAN_LAYER_PATTERN = re.compile(r"^prakiraan_(\d{4})_(1[0-2]|[1-9])$")

# 1x1 PNG transparan minimal untuk respons mock WMS offline
_SAMPLE_PNG_1X1 = base64.b64decode(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII="
)


class InvalidMagmaLayerError(ValueError):
    """Dilempar ketika nama layer pmbgi tidak termasuk daftar resmi atau format bulan salah."""


def resolve_pmbgi_layer(layer_name: str) -> str:
    """Memvalidasi nama layer pmbgi dan mengembalikan bentuk `pmbgi:<nama_layer>`."""
    clean = layer_name.strip()
    if clean.startswith(f"{PMBGI_WORKSPACE}:"):
        clean = clean[len(PMBGI_WORKSPACE) + 1 :]

    if clean in PMBGI_STATIC_LAYERS or PRAKIRAAN_LAYER_PATTERN.match(clean):
        return f"{PMBGI_WORKSPACE}:{clean}"

    raise InvalidMagmaLayerError(
        f"Layer '{layer_name}' tidak valid. Gunakan layer resmi workspace '{PMBGI_WORKSPACE}' "
        "atau format 'prakiraan_<tahun_4digit>_<bulan_tanpa_leading_zero>'."
    )


def build_pmbgi_layer_catalog(now: datetime | None = None) -> MagmaLayerListResponse:
    """Membangun katalog layer resmi workspace `pmbgi`."""
    current = now or datetime.now(UTC)
    layers = [
        MagmaLayerInfo(
            name=name,
            qualified_name=f"{PMBGI_WORKSPACE}:{name}",
            title=title,
            category=category,
            is_dynamic_monthly=False,
        )
        for name, (title, category) in PMBGI_STATIC_LAYERS.items()
    ]
    forecast_name = f"prakiraan_{current.year}_{current.month}"
    layers.append(
        MagmaLayerInfo(
            name=forecast_name,
            qualified_name=f"{PMBGI_WORKSPACE}:{forecast_name}",
            title=f"Prakiraan Gerakan Tanah ({current.month}/{current.year})",
            category="gerakan_tanah",
            is_dynamic_monthly=True,
        )
    )
    return MagmaLayerListResponse(
        workspace=PMBGI_WORKSPACE,
        source=MAGMA_SOURCE_NAME,
        disclaimer=MAGMA_DISCLAIMER,
        layers=layers,
    )


class MagmaUpstreamError(Exception):
    """Dilempar ketika komunikasi ke server MAGMA gagal dan tidak ada cache stale."""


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

    def list_layers(self) -> MagmaLayerListResponse:
        """Mengembalikan katalog layer resmi workspace `pmbgi`."""
        return build_pmbgi_layer_catalog()

    @abstractmethod
    async def fetch_layer(
        self,
        *,
        layer_name: str,
        service: Literal["wms", "wfs"] = "wms",
        bbox: str | None = None,
        width: int = 512,
        height: int = 512,
        srs: str = "EPSG:4326",
    ) -> tuple[bytes, str, MagmaFreshness, str]:
        """Mengambil data layer `pmbgi:<nama_layer>` (bytes, content_type, freshness, qualified)."""


class MockMagmaClient(MagmaClient):
    """Klien contoh (offline/mock) dengan data berlabel eksplisit DATA CONTOH."""

    SAMPLE_LABEL = "DATA CONTOH — bukan data live MAGMA Indonesia"

    def __init__(
        self,
        *,
        cache: TTLCache[list[MagmaStatusItem]] | None = None,
        layer_cache: TTLCache[tuple[bytes, str]] | None = None,
        rate_policy: MagmaRatePolicy | None = None,
        cache_ttl_seconds: float = 60.0,
        layer_cache_ttl_seconds: float = 300.0,
        stale_max_age_seconds: float = 86400.0,
    ) -> None:
        self._cache = cache or TTLCache(
            default_ttl_seconds=cache_ttl_seconds,
            default_stale_max_age_seconds=stale_max_age_seconds,
        )
        self._layer_cache = layer_cache or TTLCache(
            default_ttl_seconds=layer_cache_ttl_seconds,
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

    async def fetch_layer(
        self,
        *,
        layer_name: str,
        service: Literal["wms", "wfs"] = "wms",
        bbox: str | None = None,
        width: int = 512,
        height: int = 512,
        srs: str = "EPSG:4326",
    ) -> tuple[bytes, str, MagmaFreshness, str]:
        qualified = resolve_pmbgi_layer(layer_name)
        cache_key = f"mock:{service}:{qualified}:{bbox}:{width}x{height}:{srs}"
        cached = self._layer_cache.get(cache_key)
        if cached is not None:
            data, content_type = cached.value
            return data, content_type, MagmaFreshness.CACHE, qualified

        if service == "wfs":
            payload = json.dumps(
                {
                    "type": "FeatureCollection",
                    "layer": qualified,
                    "is_sample": True,
                    "sample_label": self.SAMPLE_LABEL,
                    "features": [],
                }
            ).encode("utf-8")
            content_type = "application/json"
        else:
            payload = _SAMPLE_PNG_1X1
            content_type = "image/png"

        self._layer_cache.set(cache_key, (payload, content_type))
        return payload, content_type, MagmaFreshness.FRESH, qualified


class SnapshotMagmaClient(MagmaClient):
    """Klien fallback yang membaca snapshot data asli MAGMA dari disk server.

    Menampilkan `fetched_at` asli saat snapshot diambil dan menurunkan status
    `freshness` menjadi `stale` bila melewati `stale_max_age_seconds`.
    """

    def __init__(
        self,
        *,
        snapshot_store: MagmaSnapshotStore,
        stale_max_age_seconds: float = 86400.0,
    ) -> None:
        self._snapshot_store = snapshot_store
        self._stale_max_age_seconds = stale_max_age_seconds

    async def fetch_status(
        self,
        *,
        hazard_type: str | None = None,
        region: str | None = None,
    ) -> MagmaStatusListResponse:
        snapshot = self._snapshot_store.load()
        if snapshot is None:
            raise MagmaUpstreamError(
                "Snapshot MAGMA belum tersedia. Jalankan POST /api/v1/admin/magma/snapshot "
                "terlebih dahulu dengan akun admin."
            )

        now = datetime.now(UTC)
        age_seconds = (now - snapshot.fetched_at).total_seconds()
        freshness = (
            MagmaFreshness.STALE
            if age_seconds > self._stale_max_age_seconds
            else MagmaFreshness.CACHE
        )

        items = [
            item.model_copy(
                update={
                    "fetched_at": snapshot.fetched_at,
                    "freshness": freshness,
                    "is_sample": False,
                }
            )
            for item in snapshot.items
        ]
        if hazard_type:
            target_type = hazard_type.strip().lower()
            items = [item for item in items if item.hazard_type.lower() == target_type]
        if region:
            target_region = region.strip().lower()
            items = [item for item in items if target_region in item.region.lower()]

        return MagmaStatusListResponse(
            mode=MagmaMode.SNAPSHOT,
            disclaimer=MAGMA_DISCLAIMER,
            fetched_at=snapshot.fetched_at,
            items=items,
        )

    async def fetch_layer(
        self,
        *,
        layer_name: str,
        service: Literal["wms", "wfs"] = "wms",
        bbox: str | None = None,
        width: int = 512,
        height: int = 512,
        srs: str = "EPSG:4326",
    ) -> tuple[bytes, str, MagmaFreshness, str]:
        raise MagmaUpstreamError(
            "Mode snapshot tidak menyediakan proxy layer WMS/WFS langsung."
        )


class RealMagmaClient(MagmaClient):
    """Klien resmi API MAGMA Indonesia (PVMBG) & GeoServer workspace `pmbgi`.

    Membungkus:
    - Penyimpanan token persisten (`MagmaTokenStore`) + `MagmaRatePolicy` (login maks 1x/jam)
    - `MagmaRatePolicy.acquire_data_fetch_slot` (jarak polling upstream >= 3 detik)
    - `TTLCache` untuk melayani pembacaan berulang dan fallback `stale`.
    """

    def __init__(
        self,
        *,
        base_url: str,
        app_id: str,
        secret_key: str,
        auth_path: str = "/api/login/stakeholder",
        status_path: str = "/api/v2/volcano/var",
        geoserver_url: str = "",
        rate_policy: MagmaRatePolicy | None = None,
        token_store: MagmaTokenStore | None = None,
        cache: TTLCache[list[MagmaStatusItem]] | None = None,
        layer_cache: TTLCache[tuple[bytes, str]] | None = None,
        cache_ttl_seconds: float = 60.0,
        layer_cache_ttl_seconds: float = 300.0,
        stale_max_age_seconds: float = 86400.0,
        transport: httpx.AsyncBaseTransport | None = None,
    ) -> None:
        self._base_url = base_url.rstrip("/")
        self._app_id = app_id
        self._secret_key = secret_key
        self._auth_path = auth_path if auth_path.startswith("/") else f"/{auth_path}"
        self._status_path = status_path if status_path.startswith("/") else f"/{status_path}"
        self._geoserver_url = (
            geoserver_url.rstrip("/") if geoserver_url else f"{self._base_url}/geoserver"
        )
        self._rate_policy = rate_policy or MagmaRatePolicy()
        self._token_store = token_store
        self._cache = cache or TTLCache(
            default_ttl_seconds=cache_ttl_seconds,
            default_stale_max_age_seconds=stale_max_age_seconds,
            clock=self._rate_policy._clock,
        )
        self._layer_cache = layer_cache or TTLCache(
            default_ttl_seconds=layer_cache_ttl_seconds,
            default_stale_max_age_seconds=stale_max_age_seconds,
            clock=self._rate_policy._clock,
        )
        self._transport = transport
        self._http_client: httpx.AsyncClient | None = None

    _WAF_WARMUP_URL = "https://vsi.esdm.go.id/portalmbg/"
    _BROWSER_USER_AGENT = (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36"
    )
    _DEFAULT_HEADERS = {
        "User-Agent": _BROWSER_USER_AGENT,
        "Referer": "https://esdm.go.id",
    }

    def _get_http_client(self) -> httpx.AsyncClient:
        """Mengembalikan SATU httpx.AsyncClient bersama agar cookie jar WAF tetap aktif."""
        if self._http_client is None or self._http_client.is_closed:
            self._http_client = httpx.AsyncClient(
                timeout=15.0,
                headers=dict(self._DEFAULT_HEADERS),
                transport=self._transport,
            )
        return self._http_client

    async def _warmup_waf_cookies(self, client: httpx.AsyncClient) -> None:
        """Melakukan 1x GET ke /portalmbg/ untuk memperoleh cookie sesi TS* dari WAF."""
        try:
            await client.get(self._WAF_WARMUP_URL)
        except httpx.HTTPError as exc:
            logger.info(
                "MAGMA WAF warmup skipped (%s)",
                type(exc).__name__,
            )

    async def _ensure_bearer_token(self, client: httpx.AsyncClient) -> str:
        """Mengambil token dari cache/store persisten atau login ulang (maks 1x/jam)."""
        cached = self._rate_policy._token_cache.get(MagmaRatePolicy.TOKEN_CACHE_KEY)
        if cached is not None:
            return cached.value

        if self._token_store is not None:
            persisted = self._token_store.load()
            if persisted is not None:
                self._rate_policy._token_cache.set(
                    MagmaRatePolicy.TOKEN_CACHE_KEY, persisted.token
                )
                return persisted.token

        if not self._base_url or not self._app_id or not self._secret_key:
            raise MagmaUpstreamError(
                "Konfigurasi MAGMA_BASE_URL, MAGMA_APP_ID, dan MAGMA_SECRET_KEY wajib diisi."
            )

        self._rate_policy.login_limiter.check_or_raise()
        await self._warmup_waf_cookies(client)
        login_url = f"{self._base_url}{self._auth_path}"
        logger.info("MAGMA login request: POST %s (tanpa query)", login_url)
        # Sesuai dokumentasi resmi MAGMA Open API v2 (Postman):
        # POST /api/login/stakeholder?app_id=...&secret_key=... (query param, tanpa JSON body)
        try:
            response = await client.post(
                login_url,
                params={"app_id": self._app_id, "secret_key": self._secret_key},
                headers={"Referer": "https://esdm.go.id"},
            )
        except httpx.HTTPError as exc:
            logger.error(
                "MAGMA login network error: POST %s (%s)",
                login_url,
                type(exc).__name__,
            )
            raise MagmaUpstreamError(
                f"Gagal menghubungi endpoint login MAGMA: {login_url} ({type(exc).__name__})"
            ) from None

        logger.info("MAGMA login response status: %s", response.status_code)
        if response.status_code >= 400:
            logger.error(
                "MAGMA login HTTP error: POST %s -> status %s",
                login_url,
                response.status_code,
            )
            raise MagmaUpstreamError(
                f"Login MAGMA gagal di {login_url} (HTTP {response.status_code})"
            )
        body = response.json()
        token = body.get("token")
        if not token or not isinstance(token, str):
            raise MagmaUpstreamError(
                "Respons login MAGMA tidak mengandung field 'token' sesuai dokumentasi v2."
            )

        now = datetime.now(UTC)
        expired_at = parse_magma_expiry(body.get("expired_at"))
        days_raw = body.get("days_remaining")
        days_remaining = int(days_raw) if isinstance(days_raw, int) else None

        self._rate_policy._token_cache.set(MagmaRatePolicy.TOKEN_CACHE_KEY, token)
        if self._token_store is not None:
            self._token_store.save(
                StoredMagmaToken(
                    token=token,
                    fetched_at=now,
                    expired_at=expired_at,
                    days_remaining=days_remaining,
                )
            )
        return token

    @staticmethod
    def _parse_datetime(raw: Any, fallback: datetime) -> datetime:
        if isinstance(raw, str) and raw.strip():
            text = raw.strip()
            for candidate in (text, text.replace(" ", "T")):
                try:
                    parsed = datetime.fromisoformat(candidate.replace("Z", "+00:00"))
                    return parsed if parsed.tzinfo else parsed.replace(tzinfo=UTC)
                except ValueError:
                    continue
        return fallback

    def _parse_var_item(
        self, entry: dict[str, Any], fetched_at: datetime
    ) -> MagmaStatusItem | None:
        """Memetakan 1 item dari `GET /api/v2/volcano/var` sesuai skema Postman resmi."""
        ga = entry.get("gunung_api")
        if not isinstance(ga, dict):
            return None
        lap = entry.get("laporan_terakhir") or {}
        coords = ga.get("koordinat") or {}

        lat_raw = coords.get("latitude")
        lng_raw = coords.get("longitude")
        if lat_raw is None or lng_raw is None:
            return None

        code = str(ga.get("code") or "UNK").strip()
        name = str(ga.get("nama") or f"Gunung Api {code}").strip()
        status_val = ga.get("status")
        notice = str(lap.get("noticenumber") or "latest").strip()
        visual_desc = str(((lap.get("visual") or {}).get("deskripsi")) or "").strip()
        rekomendasi = str(lap.get("rekomendasi") or "").strip()

        parts = [f"{name} — Status: {status_val}."]
        if visual_desc:
            parts.append(visual_desc)
        if rekomendasi:
            parts.append(f"Rekomendasi: {rekomendasi}")
        raw_text = " ".join(parts).strip()

        region_desc = str(ga.get("deskripsi") or "").strip() or "Indonesia"
        issued_at = self._parse_datetime(lap.get("tanggal"), fetched_at)

        return MagmaStatusItem(
            id=f"var-{code}-{notice}",
            source=MAGMA_SOURCE_NAME,
            issued_at=issued_at,
            fetched_at=fetched_at,
            freshness=MagmaFreshness.FRESH,
            raw_text=raw_text,
            name=name,
            hazard_type="gunung_api",
            region=region_desc,
            coordinates=Coordinates(lat=float(lat_raw), lng=float(lng_raw)),
            is_sample=False,
            sample_label=None,
        )

    def _parse_status_items(
        self, payload: dict[str, Any] | list[Any], fetched_at: datetime
    ) -> list[MagmaStatusItem]:
        # `/api/v2/volcano/var` mengembalikan array polos JSON `[...]`.
        if isinstance(payload, list):
            raw_items = payload
        else:
            raw_items = payload.get("data", payload.get("items", []))
        if not isinstance(raw_items, list):
            return []

        items: list[MagmaStatusItem] = []
        for entry in raw_items:
            if not isinstance(entry, dict):
                continue
            if "gunung_api" in entry:
                mapped = self._parse_var_item(entry, fetched_at=fetched_at)
                if mapped is not None:
                    items.append(mapped)
        return items

    async def fetch_raw_status(self) -> dict[str, Any] | list[Any]:
        """Mengambil payload mentah endpoint status (tanpa token/secret di hasil)."""
        self._rate_policy.acquire_data_fetch_slot()
        client = self._get_http_client()
        token = await self._ensure_bearer_token(client)
        res = await client.get(
            f"{self._base_url}{self._status_path}",
            headers={
                "Authorization": f"Bearer {token}",
                "Referer": "https://esdm.go.id",
            },
        )
        res.raise_for_status()
        return res.json()

    async def fetch_status(
        self,
        *,
        hazard_type: str | None = None,
        region: str | None = None,
    ) -> MagmaStatusListResponse:
        cache_key = "magma_real_status_all"
        now = datetime.now(UTC)
        cached = self._cache.get(cache_key)

        if cached is not None:
            items = [
                item.model_copy(update={"freshness": MagmaFreshness.CACHE}) for item in cached.value
            ]
        else:
            try:
                self._rate_policy.acquire_data_fetch_slot()
                client = self._get_http_client()
                token = await self._ensure_bearer_token(client)
                status_url = f"{self._base_url}{self._status_path}"
                token_preview = f"{token[:6]}... (len={len(token)})"
                logger.info(
                    "MAGMA VAR request: GET %s | Authorization: Bearer %s",
                    status_url,
                    token_preview,
                )
                res = await client.get(
                    status_url,
                    headers={
                        "Authorization": f"Bearer {token}",
                        "Referer": "https://esdm.go.id",
                    },
                )
                logger.info(
                    "MAGMA VAR response status: %s | body[:300]: %s",
                    res.status_code,
                    res.text[:300],
                )
                res.raise_for_status()
                items = self._parse_status_items(res.json(), fetched_at=now)
                self._cache.set(cache_key, items)
            except (RateLimitExceededError, httpx.HTTPError, MagmaUpstreamError) as exc:
                logger.exception("MAGMA fetch_status error: %s", exc)
                stale = self._cache.get(cache_key, allow_stale=True)
                if stale is not None:
                    items = [
                        item.model_copy(update={"freshness": MagmaFreshness.STALE})
                        for item in stale.value
                    ]
                elif isinstance(exc, RateLimitExceededError):
                    raise
                else:
                    raise MagmaUpstreamError(f"Gagal mengambil status MAGMA: {exc}") from exc

        if hazard_type:
            target_type = hazard_type.strip().lower()
            items = [item for item in items if item.hazard_type.lower() == target_type]
        if region:
            target_region = region.strip().lower()
            items = [item for item in items if target_region in item.region.lower()]

        return MagmaStatusListResponse(
            mode=MagmaMode.REAL,
            disclaimer=MAGMA_DISCLAIMER,
            fetched_at=now,
            items=items,
        )

    async def fetch_layer(
        self,
        *,
        layer_name: str,
        service: Literal["wms", "wfs"] = "wms",
        bbox: str | None = None,
        width: int = 512,
        height: int = 512,
        srs: str = "EPSG:4326",
    ) -> tuple[bytes, str, MagmaFreshness, str]:
        qualified = resolve_pmbgi_layer(layer_name)
        cache_key = f"real:{service}:{qualified}:{bbox}:{width}x{height}:{srs}"
        cached = self._layer_cache.get(cache_key)
        if cached is not None:
            data, content_type = cached.value
            return data, content_type, MagmaFreshness.CACHE, qualified

        try:
            self._rate_policy.acquire_data_fetch_slot()
            client = self._get_http_client()
            token = await self._ensure_bearer_token(client)
            if service == "wfs":
                endpoint = f"{self._geoserver_url}/{PMBGI_WORKSPACE}/ows"
                params: dict[str, str | int] = {
                    "service": "WFS",
                    "version": "1.0.0",
                    "request": "GetFeature",
                    "typeName": qualified,
                    "outputFormat": "application/json",
                }
                if bbox:
                    params["bbox"] = bbox
            else:
                endpoint = f"{self._geoserver_url}/{PMBGI_WORKSPACE}/wms"
                params = {
                    "service": "WMS",
                    "version": "1.1.1",
                    "request": "GetMap",
                    "layers": qualified,
                    "styles": "",
                    "bbox": bbox or "94.5,-11.5,141.5,6.5",
                    "width": width,
                    "height": height,
                    "srs": srs,
                    "format": "image/png",
                    "transparent": "true",
                }
            res = await client.get(
                endpoint,
                params=params,
                headers={"Authorization": f"Bearer {token}"},
            )
            res.raise_for_status()
            content_type = res.headers.get(
                "content-type", "application/json" if service == "wfs" else "image/png"
            )
            payload = res.content
            self._layer_cache.set(cache_key, (payload, content_type))
            return payload, content_type, MagmaFreshness.FRESH, qualified
        except (RateLimitExceededError, httpx.HTTPError, MagmaUpstreamError) as exc:
            stale = self._layer_cache.get(cache_key, allow_stale=True)
            if stale is not None:
                data, content_type = stale.value
                return data, content_type, MagmaFreshness.STALE, qualified
            if isinstance(exc, RateLimitExceededError):
                raise
            raise MagmaUpstreamError(f"Gagal mengambil layer '{qualified}': {exc}") from exc


def build_magma_client(settings: Settings | None = None) -> MagmaClient:
    """Memilih MockMagmaClient, SnapshotMagmaClient, atau RealMagmaClient berdasarkan MAGMA_MODE."""
    cfg = settings or get_settings()
    if cfg.magma_mode == "snapshot":
        return SnapshotMagmaClient(
            snapshot_store=MagmaSnapshotStore(cfg.magma_snapshot_path),
            stale_max_age_seconds=float(cfg.magma_stale_max_age_seconds),
        )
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
            auth_path=cfg.magma_auth_path,
            status_path=cfg.magma_status_path,
            geoserver_url=cfg.magma_geoserver_url,
            rate_policy=rate_policy,
            token_store=MagmaTokenStore(cfg.magma_token_store_path),
            cache_ttl_seconds=float(cfg.magma_data_cache_ttl_seconds),
            layer_cache_ttl_seconds=float(cfg.magma_layer_cache_ttl_seconds),
            stale_max_age_seconds=float(cfg.magma_stale_max_age_seconds),
        )
    return MockMagmaClient(
        rate_policy=rate_policy,
        cache_ttl_seconds=float(cfg.magma_data_cache_ttl_seconds),
        layer_cache_ttl_seconds=float(cfg.magma_layer_cache_ttl_seconds),
        stale_max_age_seconds=float(cfg.magma_stale_max_age_seconds),
    )
