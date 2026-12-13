"""Pengujian RealMagmaClient (v2), token persisten, SnapshotMagmaClient, dan layer pmbgi."""

from datetime import UTC, datetime, timedelta
from pathlib import Path

import httpx
import pytest
from app.services.magma_client import (
    InvalidMagmaLayerError,
    MagmaUpstreamError,
    RealMagmaClient,
    SnapshotMagmaClient,
    resolve_pmbgi_layer,
)
from app.services.magma_store import MagmaSnapshotStore, MagmaTokenStore
from app.services.rate_limiter import MagmaRatePolicy
from fastapi.testclient import TestClient

# Contoh respons resmi langsung dari koleksi Postman MAGMA Open API v2 (Ili Lewotolok).
_POSTMAN_VAR_SAMPLE = [
    {
        "gunung_api": {
            "code": "LEW",
            "nama": "Ili Lewotolok",
            "deskripsi": (
                "Terletak di Kab/Kota Larantuka, Nusa Tenggara Timur dengan posisi geografis "
                "di Latitude -8.272°LU, Longitude 123.505°BT dan memiliki ketinggian 1423.0 mdpl"
            ),
            "status": 2,
            "koordinat": {
                "latitude": -8.272,
                "longitude": 123.505,
            },
            "elevation": 1423.0,
        },
        "laporan_terakhir": {
            "noticenumber": "202612042400",
            "tanggal": "2026-12-04",
            "dibuat_oleh": "Yeremias Kristianto Pugel, A.Md.",
            "visual": {
                "deskripsi": (
                    "Gunung api terlihat jelas hingga tertutup Kabut 0-III. "
                    "Teramati asap kawah utama berwarna putih dengan intensitas sedang-tebal."
                ),
                "lainnya": "Nihil ",
            },
            "rekomendasi": (
                "1. Masyarakat di sekitar G. Ili Lewotolok agar tidak memasuki radius 2 km."
            ),
        },
    }
]


class _FakeClock:
    def __init__(self, start: float = 1000.0) -> None:
        self.now = start

    def __call__(self) -> float:
        return self.now

    def advance(self, seconds: float) -> None:
        self.now += seconds


def test_resolve_pmbgi_layer_allowlist_and_monthly_regex() -> None:
    assert resolve_pmbgi_layer("KRB_GA_2023_KSP") == "pmbgi:KRB_GA_2023_KSP"
    assert resolve_pmbgi_layer("pmbgi:ga_rek") == "pmbgi:ga_rek"
    assert resolve_pmbgi_layer("zkgt_indonesia") == "pmbgi:zkgt_indonesia"
    assert resolve_pmbgi_layer("krb_gempa_bumi_indonesia") == "pmbgi:krb_gempa_bumi_indonesia"
    assert resolve_pmbgi_layer("krb_tsunami_indonesia") == "pmbgi:krb_tsunami_indonesia"
    assert (
        resolve_pmbgi_layer("peta_potensi_tsunami_indonesia")
        == "pmbgi:peta_potensi_tsunami_indonesia"
    )
    assert resolve_pmbgi_layer("prakiraan_2026_1") == "pmbgi:prakiraan_2026_1"
    assert resolve_pmbgi_layer("prakiraan_2026_10") == "pmbgi:prakiraan_2026_10"
    assert resolve_pmbgi_layer("prakiraan_2026_12") == "pmbgi:prakiraan_2026_12"

    for bad in ("prakiraan_2026_01", "prakiraan_2026_13", "prakiraan_26_1", "../secret", "unknown"):
        with pytest.raises(InvalidMagmaLayerError):
            resolve_pmbgi_layer(bad)


def test_magma_layers_endpoints_and_validation(client: TestClient) -> None:
    catalog = client.get("/api/v1/magma/layers")
    assert catalog.status_code == 200
    body = catalog.json()
    assert body["workspace"] == "pmbgi"
    names = {layer["name"] for layer in body["layers"]}
    assert "KRB_GA_2023_KSP" in names
    assert "zkgt_indonesia" in names

    wms = client.get("/api/v1/magma/layers/KRB_GA_2023_KSP?service=wms")
    assert wms.status_code == 200
    assert wms.headers["content-type"].startswith("image/png")
    assert wms.headers["x-magma-layer"] == "pmbgi:KRB_GA_2023_KSP"

    wfs = client.get("/api/v1/magma/layers/prakiraan_2026_12?service=wfs")
    assert wfs.status_code == 200
    assert wfs.json()["layer"] == "pmbgi:prakiraan_2026_12"

    invalid = client.get("/api/v1/magma/layers/prakiraan_2026_01")
    assert invalid.status_code == 400
    assert invalid.json()["error"]["code"] == "INVALID_MAGMA_LAYER"


@pytest.mark.asyncio
async def test_real_magma_client_uses_v2_login_query_params_var_mapper_and_persistent_token(
    tmp_path: Path,
) -> None:
    clock = _FakeClock(start=5000.0)
    calls = {"login": 0, "var": 0, "wms": 0}
    fail_upstream = False
    token_file = tmp_path / "magma_token.json"

    def handler(request: httpx.Request) -> httpx.Response:
        nonlocal fail_upstream
        if request.url.path == "/data/api/login/stakeholder":
            calls["login"] += 1
            # Wajib query parameter, tanpa JSON body
            assert request.url.params.get("app_id") == "app-id-test"
            assert request.url.params.get("secret_key") == "secret-test"
            assert request.content == b""
            return httpx.Response(
                200,
                json={
                    "token": "tok-magma-v2-test",
                    "type": "Bearer",
                    "days_remaining": 624,
                    "expired_at": "2028-04-09 00:00:00",
                },
            )
        if request.url.path == "/data/api/v2/volcano/var":
            calls["var"] += 1
            assert request.headers.get("authorization") == "Bearer tok-magma-v2-test"
            if fail_upstream:
                return httpx.Response(503, json={"message": "upstream down"})
            return httpx.Response(200, json=_POSTMAN_VAR_SAMPLE)
        if "/geoserver/pmbgi/wms" in request.url.path:
            calls["wms"] += 1
            assert request.headers.get("authorization") == "Bearer tok-magma-v2-test"
            return httpx.Response(200, content=b"PNGDATA", headers={"content-type": "image/png"})
        return httpx.Response(404)

    client = RealMagmaClient(
        base_url="https://magma.example.test/data",
        app_id="app-id-test",
        secret_key="secret-test",
        rate_policy=MagmaRatePolicy(clock=clock),
        token_store=MagmaTokenStore(token_file),
        cache_ttl_seconds=60.0,
        stale_max_age_seconds=3600.0,
        transport=httpx.MockTransport(handler),
    )

    first = await client.fetch_status()
    assert first.mode.value == "real"
    assert len(first.items) == 1
    item = first.items[0]
    assert item.id == "var-LEW-202612042400"
    assert item.name == "Ili Lewotolok"
    assert item.hazard_type == "gunung_api"
    assert item.coordinates.lat == -8.272
    assert item.coordinates.lng == 123.505
    assert item.freshness.value == "fresh"
    assert item.is_sample is False
    assert "Ili Lewotolok — Status: 2." in item.raw_text
    assert "radius 2 km" in item.raw_text
    assert calls["login"] == 1
    assert calls["var"] == 1
    assert token_file.exists()

    # Dalam TTL -> dari cache memori
    clock.advance(10.0)
    second = await client.fetch_status()
    assert second.items[0].freshness.value == "cache"
    assert calls["login"] == 1
    assert calls["var"] == 1

    # Simulasi server restart (instance baru) -> reuse token persisten tanpa login ulang
    restarted_client = RealMagmaClient(
        base_url="https://magma.example.test/data",
        app_id="app-id-test",
        secret_key="secret-test",
        rate_policy=MagmaRatePolicy(clock=_FakeClock(start=9000.0)),
        token_store=MagmaTokenStore(token_file),
        cache_ttl_seconds=60.0,
        stale_max_age_seconds=3600.0,
        transport=httpx.MockTransport(handler),
    )
    restarted = await restarted_client.fetch_status()
    assert len(restarted.items) == 1
    assert calls["login"] == 1
    assert calls["var"] == 2

    # Setelah TTL habis & upstream gagal -> fallback stale
    clock.advance(70.0)
    fail_upstream = True
    stale = await client.fetch_status()
    assert stale.items[0].freshness.value == "stale"
    assert stale.items[0].raw_text == item.raw_text


@pytest.mark.asyncio
async def test_snapshot_magma_client_preserves_fetched_at_and_marks_stale(tmp_path: Path) -> None:
    snap_store = MagmaSnapshotStore(tmp_path / "magma_snapshot.json")
    snap_client = SnapshotMagmaClient(snapshot_store=snap_store, stale_max_age_seconds=3600.0)

    # Belum ada snapshot -> error eksplisit
    with pytest.raises(MagmaUpstreamError):
        await snap_client.fetch_status()

    # Simpan snapshot baru (masih dalam batas stale_max_age)
    mapper_client = RealMagmaClient(
        base_url="https://magma.example.test/data",
        app_id="x",
        secret_key="y",
    )
    recent_time = datetime.now(UTC) - timedelta(minutes=10)
    items = mapper_client._parse_status_items(_POSTMAN_VAR_SAMPLE, fetched_at=recent_time)
    snap_store.save(
        fetched_at=recent_time,
        source_path="/api/v2/volcano/var",
        items=items,
    )

    loaded = await snap_client.fetch_status()
    assert loaded.mode.value == "snapshot"
    assert loaded.fetched_at == recent_time
    assert loaded.items[0].freshness.value == "cache"
    assert loaded.items[0].is_sample is False

    # Snapshot > stale_max_age -> wajib ditandai stale
    old_time = datetime.now(UTC) - timedelta(hours=25)
    snap_store.save(
        fetched_at=old_time,
        source_path="/api/v2/volcano/var",
        items=items,
    )
    stale_loaded = await snap_client.fetch_status()
    assert stale_loaded.fetched_at == old_time
    assert stale_loaded.items[0].freshness.value == "stale"
