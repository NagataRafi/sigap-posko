"""Unit test aturan rate limit MAGMA (1x/jam login & >=3 detik polling) + TTLCache."""

import pytest
from app.core.config import Settings
from app.services.cache import TTLCache
from app.services.magma_client import MockMagmaClient, RealMagmaClient, build_magma_client
from app.services.rate_limiter import MagmaRatePolicy, RateLimitExceededError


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
