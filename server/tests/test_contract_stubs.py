"""Pengujian kesesuaian kontrak OpenAPI dan seluruh stub endpoint v1."""

from pathlib import Path

import yaml
from app.api.v1.points import BALAI_DESA_ID, LAPANGAN_SMPN2_ID
from app.api.v1.posko import DEMO_POSKO_ID
from fastapi.testclient import TestClient

from tests.conftest import make_auth_header


def test_openapi_yaml_matches_implemented_fastapi_routes(client: TestClient) -> None:
    spec_path = Path(__file__).resolve().parents[2] / "docs" / "api" / "openapi.yaml"
    spec = yaml.safe_load(spec_path.read_text(encoding="utf-8"))

    assert spec["openapi"] == "3.1.0"
    documented_ops: set[tuple[str, str]] = set()
    for path, methods in spec["paths"].items():
        for method in methods:
            if method.lower() in {"get", "post", "put", "patch", "delete"}:
                documented_ops.add((f"/api/v1{path}", method.upper()))

    app_schema = client.get("/openapi.json").json()
    implemented_ops: set[tuple[str, str]] = set()
    for path, methods in app_schema["paths"].items():
        # Normalisasi nama path parameter ({point_id} / {posko_id} -> {id})
        normalized = path.replace("{point_id}", "{id}").replace("{posko_id}", "{id}")
        for method in methods:
            if method.lower() in {"get", "post", "put", "patch", "delete"}:
                implemented_ops.add((normalized, method.upper()))

    assert documented_ops == implemented_ops


def test_magma_status_returns_verbatim_items_with_required_attribution(
    client: TestClient,
) -> None:
    res = client.get("/api/v1/magma/status?type=gunung_api")
    assert res.status_code == 200
    body = res.json()
    assert body["mode"] == "mock"
    assert len(body["items"]) == 1
    item = body["items"][0]
    assert item["source"] == "MAGMA Indonesia, PVMBG"
    assert item["freshness"] in {"fresh", "cache", "stale"}
    assert item["is_sample"] is True
    assert item["raw_text"]
    assert "issued_at" in item and "fetched_at" in item


def test_points_default_community_and_separate_status_capacity(client: TestClient) -> None:
    listed = client.get("/api/v1/points")
    assert listed.status_code == 200
    summary = listed.json()["summary_by_status"]
    assert summary["verified_volunteer"]["count"] == 1
    assert summary["community"]["count"] == 1

    created = client.post(
        "/api/v1/points",
        headers=make_auth_header("warga"),
        json={
            "name": "Halaman Masjid Al-Ikhlas",
            "category": "masjid",
            "capacity": 120,
            "has_water": True,
            "has_sanitation": True,
            "is_disability_accessible": False,
            "coordinates": {"lat": -7.67, "lng": 110.42},
        },
    )
    assert created.status_code == 201
    assert created.json()["status"] == "community"


def test_route_proxy_stub_caches_and_includes_osm_attribution(client: TestClient) -> None:
    url = f"/api/v1/route?from_lat=-7.67&from_lng=110.41&to_point_id={BALAI_DESA_ID}&mode=foot"
    first = client.get(url)
    second = client.get(url)
    assert first.status_code == 200
    assert first.json()["attribution"] == "© OpenStreetMap contributors"
    assert second.status_code == 200
    assert second.json()["cached"] is True


def test_checklists_static_json_filtering(client: TestClient) -> None:
    res = client.get("/api/v1/checklists?hazard=erupsi&vulnerable=lansia")
    assert res.status_code == 200
    groups = res.json()["groups"]
    assert len(groups) == 1
    assert groups[0]["hazard"] == "erupsi"
    item_ids = {item["id"] for item in groups[0]["items"]}
    assert "erupsi-lansia-obat" in item_ids
    assert "erupsi-balita-kebutuhan" not in item_ids


def test_validator_rbac_and_reject_requires_reason(client: TestClient) -> None:
    warga_headers = make_auth_header("warga")
    validator_headers = make_auth_header("validator")

    # Warga dilarang mengakses antrean validator
    forbidden = client.get("/api/v1/validator/queue", headers=warga_headers)
    assert forbidden.status_code == 403
    assert forbidden.json()["error"]["code"] == "FORBIDDEN"

    # Validator dapat melihat antrean, audit, approve, dan reject
    queue = client.get("/api/v1/validator/queue", headers=validator_headers)
    assert queue.status_code == 200
    assert len(queue.json()["items"]) == 1

    bad_reject = client.post(
        f"/api/v1/validator/points/{LAPANGAN_SMPN2_ID}/reject",
        headers=validator_headers,
        json={"reason": ""},
    )
    assert bad_reject.status_code == 422

    ok_reject = client.post(
        f"/api/v1/validator/points/{LAPANGAN_SMPN2_ID}/reject",
        headers=validator_headers,
        json={"reason": "Lokasi berada terlalu dekat alur sungai lahar."},
    )
    assert ok_reject.status_code == 200
    assert ok_reject.json()["new_status"] == "rejected"


def test_posko_logistics_and_shifts_stubs(client: TestClient) -> None:
    get_log = client.get(f"/api/v1/posko/{DEMO_POSKO_ID}/logistics")
    assert get_log.status_code == 200
    assert len(get_log.json()["items"]) >= 1

    put_shifts = client.put(
        f"/api/v1/posko/{DEMO_POSKO_ID}/shifts",
        headers=make_auth_header("validator"),
        json={
            "shifts": [
                {
                    "shift_name": "Malam (23:00 - 07:00 WIB)",
                    "volunteer_name": "Andi Wijaya",
                    "role_label": "Jaga Posko",
                    "starts_at": "2026-12-08T16:00:00Z",
                    "ends_at": "2026-12-09T00:00:00Z",
                }
            ]
        },
    )
    assert put_shifts.status_code == 200
    assert put_shifts.json()["shifts"][0]["volunteer_name"] == "Andi Wijaya"
