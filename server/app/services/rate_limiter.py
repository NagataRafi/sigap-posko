"""Pembatas frekuensi (rate limiter) untuk aturan kompetisi MAGMA.

Aturan wajib:
1. Login MAGMA maksimal 1x/jam (3600 detik), token bearer di-cache di server.
2. Permintaan data upstream tidak boleh polling di bawah 3 detik.
"""

import time
from collections.abc import Callable

from app.services.cache import TTLCache


class RateLimitExceededError(Exception):
    """Dilempar ketika pemanggilan dilakukan lebih cepat dari interval minimum."""

    def __init__(self, scope: str, retry_after_seconds: float) -> None:
        self.scope = scope
        self.retry_after_seconds = retry_after_seconds
        super().__init__(
            f"Batas frekuensi untuk '{scope}' terlampaui. "
            f"Coba lagi dalam {retry_after_seconds:.2f} detik."
        )


class IntervalRateLimiter:
    """Pembatas jarak minimum antar-permintaan dengan jam yang dapat disuntikkan."""

    def __init__(
        self,
        *,
        scope: str,
        min_interval_seconds: float,
        clock: Callable[[], float] | None = None,
    ) -> None:
        if min_interval_seconds <= 0:
            raise ValueError("min_interval_seconds harus lebih besar dari 0")
        self.scope = scope
        self.min_interval_seconds = min_interval_seconds
        self._clock = clock or time.monotonic
        self._last_allowed_at: float | None = None

    def check_or_raise(self) -> None:
        """Memastikan interval minimum terpenuhi lalu mencatat waktu pemanggilan."""
        now = self._clock()
        if self._last_allowed_at is not None:
            elapsed = now - self._last_allowed_at
            if elapsed < self.min_interval_seconds:
                raise RateLimitExceededError(
                    scope=self.scope,
                    retry_after_seconds=self.min_interval_seconds - elapsed,
                )
        self._last_allowed_at = now

    def can_proceed(self) -> bool:
        """Memeriksa tanpa mengubah state apakah pemanggilan berikutnya sudah diizinkan."""
        if self._last_allowed_at is None:
            return True
        return (self._clock() - self._last_allowed_at) >= self.min_interval_seconds

    def reset(self) -> None:
        self._last_allowed_at = None


class MagmaRatePolicy:
    """Menggabungkan aturan login 1x/jam (dengan cache token) dan throttle data >= 3 detik."""

    TOKEN_CACHE_KEY = "magma_bearer_token"

    def __init__(
        self,
        *,
        login_min_interval_seconds: float = 3600.0,
        token_ttl_seconds: float = 3600.0,
        min_poll_interval_seconds: float = 3.0,
        clock: Callable[[], float] | None = None,
    ) -> None:
        if login_min_interval_seconds < 3600.0:
            raise ValueError(
                "Aturan kompetisi mewajibkan login MAGMA maksimal 1x/jam (>= 3600 dtk)"
            )
        if min_poll_interval_seconds < 3.0:
            raise ValueError("Aturan kompetisi melarang polling data di bawah 3 detik")

        self._clock = clock or time.monotonic
        self.login_limiter = IntervalRateLimiter(
            scope="magma_login",
            min_interval_seconds=login_min_interval_seconds,
            clock=self._clock,
        )
        self.data_poll_limiter = IntervalRateLimiter(
            scope="magma_data_poll",
            min_interval_seconds=min_poll_interval_seconds,
            clock=self._clock,
        )
        self._token_cache: TTLCache[str] = TTLCache(
            default_ttl_seconds=token_ttl_seconds,
            default_stale_max_age_seconds=token_ttl_seconds,
            clock=self._clock,
        )

    def get_or_refresh_token(
        self,
        login_fn: Callable[[], str],
        *,
        force_refresh: bool = False,
    ) -> tuple[str, bool]:
        """Mengembalikan `(token, from_cache)`.

        Jika token masih aktif di cache (dan `force_refresh=False`), token di-reuse tanpa
        memanggil `login_fn`. Jika memaksa login ulang sebelum 1 jam, melempar
        `RateLimitExceededError`.
        """
        if not force_refresh:
            cached = self._token_cache.get(self.TOKEN_CACHE_KEY)
            if cached is not None:
                return cached.value, True

        self.login_limiter.check_or_raise()
        token = login_fn()
        self._token_cache.set(self.TOKEN_CACHE_KEY, token)
        return token, False

    def acquire_data_fetch_slot(self) -> None:
        """Memastikan permintaan data upstream tidak lebih cepat dari 3 detik."""
        self.data_poll_limiter.check_or_raise()
