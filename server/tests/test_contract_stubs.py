"""Pengujian kesesuaian kontrak OpenAPI v2 dan seluruh stub endpoint v1."""

import re
from pathlib import Path

import yaml
from app.api.v1.admin import DEMO_VALIDATOR_REQUEST_ID
from app.api.v1.points import (
    BALAI_DESA_ID,
    BALAI_DESA_KLATEN_ID,
    LAPANGAN_SMPN2_ID,
)
from app.api.v1.posko import DEMO_POSKO_ID
from fastapi.testclient import TestClient

from tests.conftest import make_auth_header

VALID_CHECKLIST: dict[str, bool] = {
    "capacity_ok": True,
    "water_ok": True,
    "toilet_ok": True,
    "disability_access_ok": True,
    "fire_protection_ok": True,
    "hazard_distance_ok": True,
}


def test_openapi_yaml_matches_implemented_fastapi_routes(client: TestClient) -> None:
    spec_path = Path(__file__).resolve().parents[2] / "docs" / "api" / "openapi.yaml"
    spec = yaml.safe_load(spec_path.read_text(encoding="utf-8"))

    assert spec["openapi"] == "3.1.0"
    assert spec["info"]["version"] == "0.2.0-skeleton"
    documented_ops: set[tuple[str, str]] = set()
    for path, methods in spec["paths"].items():
        for method in methods:
            if method.lower() in {"get", "post", "put", "patch", "delete"}:
                documented_ops.add((f"/api/v1{path}", method.upper()))

    app_schema = client.get("/openapi.json").json()
    implemented_ops: set[tuple[str, str]] = set()
    for path, methods in app_schema["paths"].items():
        # Normalisasi seluruh path parameter ({point_id}, {posko_id}, {request_id} -> {id})
        normalized = re.sub(r"\{[^}]+\}", "{id}", path)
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


def test_public_register_always_warga_and_rejects_role_field(client: TestClient) -> None:
    ok = client.post(
        "/api/v1/auth/register",
        json={
            "email": "warga.baru@sigap-posko.org",
            "password": "PasswordAman123!",
            "full_name": "Warga Baru",
        },
    )
    assert ok.status_code == 201
    assert ok.json()["user"]["role"] == "warga"

    # Upaya menyisipkan peran validator/admin lewat registrasi publik wajib ditolak 422
    for forbidden_role in ("validator", "admin"):
        bad = client.post(
            "/api/v1/auth/register",
            json={
                "email": f"{forbidden_role}.baru@sigap-posko.org",
                "password": "PasswordAman123!",
                "full_name": "Percobaan Eskalasi",
                "role": forbidden_role,
            },
        )
        assert bad.status_code == 422
        assert bad.json()["error"]["code"] == "VALIDATION_ERROR"


def test_validator_request_and_admin_approval_flow(client: TestClient) -> None:
    warga_headers = make_auth_header("warga")
    validator_headers = make_auth_header("validator")
    admin_headers = make_auth_header("admin")

    # Warga dapat mengajukan peran validator dengan bukti dokumen
    created = client.post(
        "/api/v1/auth/validator-requests",
        headers=warga_headers,
        json={
            "region_code": "34.04",
            "region_name": "Kabupaten Sleman, DI Yogyakarta",
            "organization": "FPRB Pakem",
            "document_proof_url": "https://docs.sigap-posko.local/bukti-relawan.pdf",
            "notes": "Aktif di posko desa.",
        },
    )
    assert created.status_code == 201
    assert created.json()["status"] == "pending"

    # Non-warga dilarang mengajukan / non-admin dilarang mengakses endpoint admin
    assert client.get("/api/v1/admin/validator-requests", headers=warga_headers).status_code == 403
    assert (
        client.get("/api/v1/admin/validator-requests", headers=validator_headers).status_code == 403
    )

    # Admin dapat melihat, menyetujui, atau menolak pengajuan validator
    listed = client.get("/api/v1/admin/validator-requests?status=pending", headers=admin_headers)
    assert listed.status_code == 200
    assert len(listed.json()["items"]) == 1

    approved = client.post(
        f"/api/v1/admin/validator-requests/{DEMO_VALIDATOR_REQUEST_ID}/approve",
        headers=admin_headers,
        json={"notes": "Dokumen surat tugas terverifikasi."},
    )
    assert approved.status_code == 200
    assert approved.json()["status"] == "approved"

    bad_reject = client.post(
        f"/api/v1/admin/validator-requests/{DEMO_VALIDATOR_REQUEST_ID}/reject",
        headers=admin_headers,
        json={"reason": "no"},
    )
    assert bad_reject.status_code == 422

    rejected = client.post(
        f"/api/v1/admin/validator-requests/{DEMO_VALIDATOR_REQUEST_ID}/reject",
        headers=admin_headers,
        json={"reason": "Dokumen surat tugas belum ditandatangani pengurus."},
    )
    assert rejected.status_code == 200
    assert rejected.json()["status"] == "rejected"


def test_points_default_community_and_separate_status_capacity(client: TestClient) -> None:
    listed = client.get("/api/v1/points")
    assert listed.status_code == 200
    summary = listed.json()["summary_by_status"]
    assert summary["verified_volunteer"]["count"] == 1
    assert summary["community"]["count"] == 2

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
            "region_code": "34.04",
            "region_name": "Kabupaten Sleman, DI Yogyakarta",
            "coordinates": {"lat": -7.67, "lng": 110.42},
        },
    )
    assert created.status_code == 201
    assert created.json()["status"] == "community"
    assert created.json()["region_code"] == "34.04"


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


def test_validator_approve_requires_full_checklist_and_enforces_region_scope(
    client: TestClient,
) -> None:
    warga_headers = make_auth_header("warga")
    validator_headers = make_auth_header("validator")
    admin_headers = make_auth_header("admin")

    # Warga dilarang mengakses antrean validator
    forbidden = client.get("/api/v1/validator/queue", headers=warga_headers)
    assert forbidden.status_code == 403
    assert forbidden.json()["error"]["code"] == "FORBIDDEN"

    # Validator Sleman (34.04) hanya melihat titik di Sleman, bukan Klaten (33.10)
    validator_queue = client.get("/api/v1/validator/queue", headers=validator_headers)
    assert validator_queue.status_code == 200
    validator_ids = {item["id"] for item in validator_queue.json()["items"]}
    assert str(LAPANGAN_SMPN2_ID) in validator_ids
    assert str(BALAI_DESA_KLATEN_ID) not in validator_ids

    # Admin bebas melihat seluruh wilayah (Sleman + Klaten)
    admin_queue = client.get("/api/v1/validator/queue", headers=admin_headers)
    assert admin_queue.status_code == 200
    admin_ids = {item["id"] for item in admin_queue.json()["items"]}
    assert {str(LAPANGAN_SMPN2_ID), str(BALAI_DESA_KLATEN_ID)} <= admin_ids

    # Approve tanpa body atau checklist tidak lengkap -> 422
    no_body = client.post(
        f"/api/v1/validator/points/{LAPANGAN_SMPN2_ID}/approve",
        headers=validator_headers,
    )
    assert no_body.status_code == 422
    assert no_body.json()["error"]["code"] == "VALIDATION_ERROR"

    incomplete = dict(VALID_CHECKLIST)
    del incomplete["hazard_distance_ok"]
    partial = client.post(
        f"/api/v1/validator/points/{LAPANGAN_SMPN2_ID}/approve",
        headers=validator_headers,
        json={"checklist": incomplete},
    )
    assert partial.status_code == 422

    # Approve lengkap di dalam wilayah Sleman -> 200 dan checklist tercatat
    ok_approve = client.post(
        f"/api/v1/validator/points/{LAPANGAN_SMPN2_ID}/approve",
        headers=validator_headers,
        json={"checklist": VALID_CHECKLIST, "notes": "Pengecekan lapangan lengkap."},
    )
    assert ok_approve.status_code == 200
    assert ok_approve.json()["new_status"] == "verified_volunteer"
    assert ok_approve.json()["checklist"] == VALID_CHECKLIST

    # Validator mencoba approve/reject titik di luar wilayahnya (Klaten 33.10) -> 403
    out_of_scope_approve = client.post(
        f"/api/v1/validator/points/{BALAI_DESA_KLATEN_ID}/approve",
        headers=validator_headers,
        json={"checklist": VALID_CHECKLIST},
    )
    assert out_of_scope_approve.status_code == 403
    assert out_of_scope_approve.json()["error"]["code"] == "OUT_OF_REGION_SCOPE"

    out_of_scope_reject = client.post(
        f"/api/v1/validator/points/{BALAI_DESA_KLATEN_ID}/reject",
        headers=validator_headers,
        json={"reason": "Lokasi berada di luar wilayah saya."},
    )
    assert out_of_scope_reject.status_code == 403
    assert out_of_scope_reject.json()["error"]["code"] == "OUT_OF_REGION_SCOPE"

    # Admin bebas menyetujui titik di luar Sleman (Klaten 33.10)
    admin_approve = client.post(
        f"/api/v1/validator/points/{BALAI_DESA_KLATEN_ID}/approve",
        headers=admin_headers,
        json={"checklist": VALID_CHECKLIST},
    )
    assert admin_approve.status_code == 200

    # Reject di dalam wilayah tanpa alasan -> 422, dengan alasan -> 200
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

    # Audit log memuat 6 kunci checklist standar
    audit = client.get("/api/v1/validator/audit", headers=validator_headers)
    assert audit.status_code == 200
    snapshot = audit.json()["items"][0]["checklist_snapshot"]
    assert set(snapshot.keys()) == set(VALID_CHECKLIST.keys())


def test_point_reports_submission_and_validator_scope_filtering(client: TestClient) -> None:
    warga_headers = make_auth_header("warga")
    validator_headers = make_auth_header("validator")
    admin_headers = make_auth_header("admin")

    # Tanpa auth -> 401
    unauth = client.post(
        f"/api/v1/points/{BALAI_DESA_ID}/reports",
        json={"type": "sign_faded"},
    )
    assert unauth.status_code == 401

    # Warga mengirim laporan kondisi titik -> 201 dengan status open
    created = client.post(
        f"/api/v1/points/{BALAI_DESA_ID}/reports",
        headers=warga_headers,
        json={
            "type": "route_blocked",
            "note": "Akses jalan utama tertutup material longsor kecil.",
            "photo": "https://uploads.sigap-posko.local/report-01.jpg",
        },
    )
    assert created.status_code == 201
    body = created.json()
    assert body["type"] == "route_blocked"
    assert body["status"] == "open"
    assert body["point_region_code"] == "34.04"

    # Validator hanya melihat laporan di wilayahnya (34.04), admin melihat semua (34.04 + 33.10)
    val_reports = client.get("/api/v1/validator/reports?status=open", headers=validator_headers)
    assert val_reports.status_code == 200
    val_regions = {item["point_region_code"] for item in val_reports.json()["items"]}
    assert val_regions == {"34.04"}

    adm_reports = client.get("/api/v1/validator/reports", headers=admin_headers)
    assert adm_reports.status_code == 200
    adm_regions = {item["point_region_code"] for item in adm_reports.json()["items"]}
    assert {"34.04", "33.10"} <= adm_regions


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
