"""Pengujian RealMagmaClient, layer pmbgi, dan keamanan validasi nama layer."""

import json

import httpx
import pytest
from app.services.magma_client import (
    InvalidMagmaLayerError,
    RealMagmaClient,
    resolve_pmbgi_layer,
)
from app.services.rate_limiter import MagmaRatePolicy
from fastapi.testclient import TestClient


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

    # Leading zero pada bulan, bulan > 12, atau path traversal wajib ditolak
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
async def test_real_magma_client_caches_token_and_falls_back_to_stale() -> None:
    clock = _FakeClock(start=5000.0)
    calls = {"login": 0, "status": 0, "wms": 0}
    fail_upstream = False

    def handler(request: httpx.Request) -> httpx.Response:
        nonlocal fail_upstream
        if request.url.path == "/api/v1/login":
            calls["login"] += 1
            return httpx.Response(200, json={"access_token": "tok-magma-123"})
        if request.url.path == "/api/v1/status":
            calls["status"] += 1
            if fail_upstream:
                return httpx.Response(503, json={"error": "upstream down"})
            return httpx.Response(
                200,
                json={
                    "data": [
                        {
                            "id": "merapi-live-1",
                            "name": "Gunung Merapi",
                            "hazard_type": "gunung_api",
                            "region": "DI Yogyakarta",
                            "raw_text": "Level III (Siaga) — Pengumuman resmi PVMBG.",
                            "lat": -7.5407,
                            "lng": 110.4457,
                            "issued_at": "2026-12-11T08:00:00Z",
                        }
                    ]
                },
            )
        if "/geoserver/pmbgi/wms" in request.url.path:
            calls["wms"] += 1
            assert request.headers.get("authorization") == "Bearer tok-magma-123"
            assert request.url.params.get("layers") == "pmbgi:KRB_GA_2023_KSP"
            return httpx.Response(200, content=b"PNGDATA", headers={"content-type": "image/png"})
        return httpx.Response(404)

    policy = MagmaRatePolicy(clock=clock)
    client = RealMagmaClient(
        base_url="https://magma.example.test",
        app_id="app-id-test",
        secret_key="secret-test",
        rate_policy=policy,
        cache_ttl_seconds=60.0,
        stale_max_age_seconds=3600.0,
        transport=httpx.MockTransport(handler),
    )

    first = await client.fetch_status()
    assert first.mode.value == "real"
    assert len(first.items) == 1
    assert first.items[0].freshness.value == "fresh"
    assert first.items[0].is_sample is False
    assert calls["login"] == 1
    assert calls["status"] == 1

    # Dalam TTL -> dilayani dari cache tanpa login/status ulang
    clock.advance(10.0)
    second = await client.fetch_status()
    assert second.items[0].freshness.value == "cache"
    assert calls["login"] == 1
    assert calls["status"] == 1

    # Ambil layer WMS pmbgi menggunakan token yang sama dari cache
    clock.advance(5.0)
    data, ctype, freshness, qualified = await client.fetch_layer(layer_name="KRB_GA_2023_KSP")
    assert data == b"PNGDATA"
    assert ctype == "image/png"
    assert freshness.value == "fresh"
    assert qualified == "pmbgi:KRB_GA_2023_KSP"
    assert calls["login"] == 1
    assert calls["wms"] == 1

    # Setelah TTL status habis dan upstream error -> fallback ke stale
    clock.advance(70.0)
    fail_upstream = True
    stale = await client.fetch_status()
    assert stale.items[0].freshness.value == "stale"
    assert json.loads(json.dumps(stale.items[0].raw_text)) == first.items[0].raw_text
