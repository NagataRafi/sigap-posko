"""Unit test aturan rate limit MAGMA, TTLCache, dan pembatas laju endpoint per IP/akun."""

import pytest
from app.api.v1.points import BALAI_DESA_ID
from app.core.config import Settings
from app.services.cache import TTLCache
from app.services.endpoint_rate_limiter import EndpointRateLimitPolicy, RateLimitRule
from app.services.magma_client import MockMagmaClient, RealMagmaClient, build_magma_client
from app.services.rate_limiter import MagmaRatePolicy, RateLimitExceededError
from fastapi.testclient import TestClient

from tests.conftest import make_auth_header


class FakeClock:
    """Jam palsu deterministik untuk menguji batas waktu tanpa sleep."""

    def __init__(self, start: float = 1000.0) -> None:
        self._now = start

    def __call__(self) -> float:
        return self._now

    def advance(self, seconds: float) -> None:
        self._now += seconds


def test_magma_login_max_once_per_hour_with_cached_token() -> None:
    clock = FakeClock()
    policy = MagmaRatePolicy(clock=clock)
    login_calls = 0

    def fake_login() -> str:
        nonlocal login_calls
        login_calls += 1
        return f"bearer-token-{login_calls}"

    # Login pertama berhasil
    token1, from_cache1 = policy.get_or_refresh_token(fake_login)
    assert token1 == "bearer-token-1"
    assert from_cache1 is False
    assert login_calls == 1

    # 30 menit kemudian: token diambil dari cache, tidak login ulang
    clock.advance(1800.0)
    token2, from_cache2 = policy.get_or_refresh_token(fake_login)
    assert token2 == "bearer-token-1"
    assert from_cache2 is True
    assert login_calls == 1

    # Memaksa login ulang sebelum 3600 detik wajib ditolak
    with pytest.raises(RateLimitExceededError) as exc_info:
        policy.get_or_refresh_token(fake_login, force_refresh=True)
    assert exc_info.value.scope == "magma_login"
    assert exc_info.value.retry_after_seconds == pytest.approx(1800.0)
    assert login_calls == 1

    # Tepat setelah 3600 detik (1 jam penuh): login ulang diizinkan
    clock.advance(1800.0)
    token3, from_cache3 = policy.get_or_refresh_token(fake_login)
    assert token3 == "bearer-token-2"
    assert from_cache3 is False
    assert login_calls == 2


def test_magma_data_poll_blocked_under_three_seconds() -> None:
    clock = FakeClock()
    policy = MagmaRatePolicy(clock=clock)

    # Permintaan pertama diizinkan
    policy.acquire_data_fetch_slot()

    # 1.5 detik kemudian ditolak
    clock.advance(1.5)
    with pytest.raises(RateLimitExceededError) as exc_info:
        policy.acquire_data_fetch_slot()
    assert exc_info.value.scope == "magma_data_poll"
    assert exc_info.value.retry_after_seconds == pytest.approx(1.5)

    # 2.99 detik total masih ditolak
    clock.advance(1.49)
    with pytest.raises(RateLimitExceededError):
        policy.acquire_data_fetch_slot()

    # Tepat 3.0 detik total -> diizinkan kembali
    clock.advance(0.01)
    policy.acquire_data_fetch_slot()


def test_magma_policy_rejects_unsafe_intervals() -> None:
    with pytest.raises(ValueError):
        MagmaRatePolicy(login_min_interval_seconds=1800.0)
    with pytest.raises(ValueError):
        MagmaRatePolicy(min_poll_interval_seconds=2.5)


def test_ttl_cache_fresh_stale_and_expired_transitions() -> None:
    clock = FakeClock()
    cache: TTLCache[str] = TTLCache(
        default_ttl_seconds=60.0,
        default_stale_max_age_seconds=300.0,
        clock=clock,
    )
    cache.set("k", "payload")

    fresh = cache.get("k")
    assert fresh is not None and fresh.is_fresh is True and fresh.is_stale is False

    # Lewat TTL 60 dtk -> tidak fresh, namun masih bisa dibaca sebagai stale
    clock.advance(75.0)
    assert cache.get("k") is None
    stale = cache.get("k", allow_stale=True)
    assert stale is not None and stale.is_fresh is False and stale.is_stale is True

    # Lewat stale_max_age 300 dtk -> hilang total
    clock.advance(250.0)
    assert cache.get("k", allow_stale=True) is None


def test_magma_client_factory_selects_mode() -> None:
    mock_client = build_magma_client(Settings(magma_mode="mock"))
    real_client = build_magma_client(Settings(magma_mode="real"))
    assert isinstance(mock_client, MockMagmaClient)
    assert isinstance(real_client, RealMagmaClient)


def test_endpoint_rate_limiter_enforces_per_ip_and_account_windows() -> None:
    clock = FakeClock()
    policy = EndpointRateLimitPolicy(
        rules={
            "login": RateLimitRule(max_requests=2, window_seconds=60.0),
            "register": RateLimitRule(max_requests=1, window_seconds=120.0),
            "upload_photo": RateLimitRule(max_requests=2, window_seconds=60.0),
            "report": RateLimitRule(max_requests=2, window_seconds=60.0),
        },
        clock=clock,
    )

    # Login: 2 kali dari IP & akun sama lolos, ke-3 ditolak; IP berbeda tetap lolos
    policy.check_login(client_ip="10.0.0.1", account_key="a@example.org")
    policy.check_login(client_ip="10.0.0.1", account_key="a@example.org")
    with pytest.raises(RateLimitExceededError):
        policy.check_login(client_ip="10.0.0.1", account_key="b@example.org")
    policy.check_login(client_ip="10.0.0.2", account_key="b@example.org")

    # Setelah jendela 60 detik lewat, login kembali diizinkan
    clock.advance(61.0)
    policy.check_login(client_ip="10.0.0.1", account_key="a@example.org")

    # Register: batas per IP
    policy.check_register(client_ip="10.0.0.1")
    with pytest.raises(RateLimitExceededError):
        policy.check_register(client_ip="10.0.0.1")

    # Upload foto & laporan: batas per akun + IP
    policy.check_upload_photo(client_ip="10.0.0.1", account_id="u-1")
    policy.check_upload_photo(client_ip="10.0.0.1", account_id="u-1")
    with pytest.raises(RateLimitExceededError):
        policy.check_upload_photo(client_ip="10.0.0.1", account_id="u-1")

    policy.check_report(client_ip="10.0.0.1", account_id="u-1")
    policy.check_report(client_ip="10.0.0.1", account_id="u-1")
    with pytest.raises(RateLimitExceededError):
        policy.check_report(client_ip="10.0.0.1", account_id="u-1")


def test_http_endpoints_return_429_uniform_error_when_rate_limited(client: TestClient) -> None:
    # Register batas default 3x/300 dtk per IP -> permintaan ke-4 mengembalikan 429
    for idx in range(3):
        res = client.post(
            "/api/v1/auth/register",
            headers={"X-Forwarded-For": "203.0.113.10"},
            json={
                "email": f"u{idx}@sigap-posko.org",
                "password": "PasswordAman123!",
                "full_name": f"Warga {idx}",
            },
        )
        assert res.status_code == 201

    limited_reg = client.post(
        "/api/v1/auth/register",
        headers={"X-Forwarded-For": "203.0.113.10"},
        json={
            "email": "u99@sigap-posko.org",
            "password": "PasswordAman123!",
            "full_name": "Warga 99",
        },
    )
    assert limited_reg.status_code == 429
    assert limited_reg.json()["error"]["code"] == "RATE_LIMITED"

    # Login batas default 5x/60 dtk -> permintaan ke-6 mengembalikan 429
    for _ in range(5):
        res = client.post(
            "/api/v1/auth/login",
            headers={"X-Forwarded-For": "203.0.113.20"},
            json={"email": "warga@sigap-posko.org", "password": "DemoPassword123!"},
        )
        assert res.status_code == 200

    limited_login = client.post(
        "/api/v1/auth/login",
        headers={"X-Forwarded-For": "203.0.113.20"},
        json={"email": "warga@sigap-posko.org", "password": "DemoPassword123!"},
    )
    assert limited_login.status_code == 429
    assert limited_login.json()["error"]["code"] == "RATE_LIMITED"

    # Laporan kondisi batas default 5x/60 dtk -> permintaan ke-6 mengembalikan 429
    warga_headers = {**make_auth_header("warga"), "X-Forwarded-For": "203.0.113.30"}
    for _ in range(5):
        res = client.post(
            f"/api/v1/points/{BALAI_DESA_ID}/reports",
            headers=warga_headers,
            json={"type": "other", "note": "Cek batas laju laporan."},
        )
        assert res.status_code == 201

    limited_report = client.post(
        f"/api/v1/points/{BALAI_DESA_ID}/reports",
        headers=warga_headers,
        json={"type": "other", "note": "Melebihi batas laju."},
    )
    assert limited_report.status_code == 429
    assert limited_report.json()["error"]["code"] == "RATE_LIMITED"
