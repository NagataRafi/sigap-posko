"""Pembatas laju (rate limiter) per IP/akun untuk endpoint sensitif API klien.

Terpisah dari `MagmaRatePolicy` (`rate_limiter.py`) yang khusus menegakkan aturan
kompetisi upstream MAGMA. Kelas ini membatasi aksi klien:
- `login` (per IP / akun)
- `register` (per IP)
- `upload_photo` (per akun / IP)
- `report` (per akun / IP)
"""

import time
from collections import deque
from collections.abc import Callable
from dataclasses import dataclass

from app.services.rate_limiter import RateLimitExceededError


@dataclass(frozen=True)
class RateLimitRule:
    """Aturan batas permintaan dalam jendela waktu geser (sliding window)."""

    max_requests: int
    window_seconds: float

    def __post_init__(self) -> None:
        if self.max_requests < 1:
            raise ValueError("max_requests harus >= 1")
        if self.window_seconds <= 0:
            raise ValueError("window_seconds harus > 0")


class SlidingWindowRateLimiter:
    """Pembatas laju jendela geser per pasangan `(action, key)` dengan jam deterministik."""

    def __init__(
        self,
        *,
        rules: dict[str, RateLimitRule],
        clock: Callable[[], float] | None = None,
    ) -> None:
        self._rules = dict(rules)
        self._clock = clock or time.monotonic
        self._buckets: dict[tuple[str, str], deque[float]] = {}

    def check_or_raise(self, *, action: str, key: str) -> None:
        """Memeriksa kuota `(action, key)` dan melempar `RateLimitExceededError` bila penuh."""
        rule = self._rules.get(action)
        if rule is None:
            raise ValueError(f"Aksi rate limit tidak dikenal: '{action}'")

        now = self._clock()
        bucket_key = (action, key)
        bucket = self._buckets.setdefault(bucket_key, deque())
        cutoff = now - rule.window_seconds

        while bucket and bucket[0] <= cutoff:
            bucket.popleft()

        if len(bucket) >= rule.max_requests:
            retry_after = max(0.0, (bucket[0] + rule.window_seconds) - now)
            raise RateLimitExceededError(
                scope=f"{action}:{key}",
                retry_after_seconds=retry_after,
            )

        bucket.append(now)

    def remaining(self, *, action: str, key: str) -> int:
        """Mengembalikan sisa kuota aktif untuk `(action, key)` tanpa mengubah state."""
        rule = self._rules.get(action)
        if rule is None:
            raise ValueError(f"Aksi rate limit tidak dikenal: '{action}'")

        now = self._clock()
        cutoff = now - rule.window_seconds
        bucket = self._buckets.get((action, key))
        if not bucket:
            return rule.max_requests
        active = sum(1 for ts in bucket if ts > cutoff)
        return max(0, rule.max_requests - active)

    def reset(self, *, action: str | None = None) -> None:
        """Mengosongkan bucket (seluruh aksi atau aksi tertentu)."""
        if action is None:
            self._buckets.clear()
            return
        keys_to_delete = [k for k in self._buckets if k[0] == action]
        for k in keys_to_delete:
            del self._buckets[k]


class EndpointRateLimitPolicy:
    """Kebijakan pembatas laju terpisah untuk login, register, upload foto, dan laporan."""

    DEFAULT_RULES: dict[str, RateLimitRule] = {
        "login": RateLimitRule(max_requests=5, window_seconds=60.0),
        "register": RateLimitRule(max_requests=3, window_seconds=300.0),
        "upload_photo": RateLimitRule(max_requests=10, window_seconds=60.0),
        "report": RateLimitRule(max_requests=5, window_seconds=60.0),
    }

    def __init__(
        self,
        *,
        rules: dict[str, RateLimitRule] | None = None,
        clock: Callable[[], float] | None = None,
    ) -> None:
        merged_rules = dict(self.DEFAULT_RULES)
        if rules:
            merged_rules.update(rules)
        self._limiter = SlidingWindowRateLimiter(rules=merged_rules, clock=clock)

    def check_login(self, *, client_ip: str, account_key: str | None = None) -> None:
        """Membatasi percobaan login per IP dan (bila tersedia) per akun/email."""
        self._limiter.check_or_raise(action="login", key=f"ip:{client_ip}")
        if account_key:
            self._limiter.check_or_raise(action="login", key=f"acct:{account_key.lower()}")

    def check_register(self, *, client_ip: str) -> None:
        """Membatasi registrasi akun publik per IP."""
        self._limiter.check_or_raise(action="register", key=f"ip:{client_ip}")

    def check_upload_photo(self, *, client_ip: str, account_id: str) -> None:
        """Membatasi unggahan foto per akun dan IP."""
        self._limiter.check_or_raise(action="upload_photo", key=f"acct:{account_id}")
        self._limiter.check_or_raise(action="upload_photo", key=f"ip:{client_ip}")

    def check_report(self, *, client_ip: str, account_id: str) -> None:
        """Membatasi pengiriman laporan kondisi titik per akun dan IP."""
        self._limiter.check_or_raise(action="report", key=f"acct:{account_id}")
        self._limiter.check_or_raise(action="report", key=f"ip:{client_ip}")

    def reset(self) -> None:
        self._limiter.reset()
