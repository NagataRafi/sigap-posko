"""Pengujian endpoint /api/v1/health, CORS, dan format galat seragam."""

from fastapi.testclient import TestClient


def test_health_returns_ok(client: TestClient) -> None:
    response = client.get("/api/v1/health")
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "ok"
    assert body["service"] == "sigap-posko-server"
    assert body["magma_mode"] == "mock"
    assert "timestamp" in body


def test_cors_allows_configured_origin(client: TestClient) -> None:
    response = client.options(
        "/api/v1/health",
        headers={
            "Origin": "http://localhost:3000",
            "Access-Control-Request-Method": "GET",
        },
    )
    assert response.status_code == 200
    assert response.headers.get("access-control-allow-origin") == "http://localhost:3000"


def test_uniform_error_shape_on_not_found_and_validation(client: TestClient) -> None:
    not_found = client.get("/api/v1/points/99999999-9999-4999-8999-999999999999")
    assert not_found.status_code == 404
    assert set(not_found.json().keys()) == {"error"}
    assert set(not_found.json()["error"].keys()) == {"code", "message"}

    invalid = client.get("/api/v1/points?lat=999")
    assert invalid.status_code == 422
    assert invalid.json()["error"]["code"] == "VALIDATION_ERROR"
    assert isinstance(invalid.json()["error"]["message"], str)
