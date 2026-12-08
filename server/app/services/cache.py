"""Lapisan cache berbasis TTL dengan dukungan status fresh/cache/stale dan jam suntikan."""

import time
from collections.abc import Callable
from dataclasses import dataclass


@dataclass(frozen=True)
class CacheLookup[T]:
    """Hasil pembacaan cache beserta status kesegaran."""

    value: T
    is_fresh: bool
    is_stale: bool
    age_seconds: float


@dataclass
class _StoredEntry[T]:
    value: T
    stored_at: float
    ttl_seconds: float
    stale_max_age_seconds: float


class TTLCache[T]:
    """Cache in-memory berbasis TTL yang terpisah dari logika klien.

    Menerima fungsi `clock` agar pengujian unit dapat menyuntikkan jam palsu
    tanpa `sleep`.
    """

    def __init__(
        self,
        default_ttl_seconds: float = 60.0,
        default_stale_max_age_seconds: float = 86400.0,
        clock: Callable[[], float] | None = None,
    ) -> None:
        if default_ttl_seconds <= 0:
            raise ValueError("default_ttl_seconds harus lebih besar dari 0")
        self._default_ttl = default_ttl_seconds
        self._default_stale_max_age = max(default_stale_max_age_seconds, default_ttl_seconds)
        self._clock = clock or time.monotonic
        self._store: dict[str, _StoredEntry[T]] = {}

    def set(
        self,
        key: str,
        value: T,
        *,
        ttl_seconds: float | None = None,
        stale_max_age_seconds: float | None = None,
    ) -> None:
        ttl = self._default_ttl if ttl_seconds is None else ttl_seconds
        stale_max = (
            self._default_stale_max_age
            if stale_max_age_seconds is None
            else max(stale_max_age_seconds, ttl)
        )
        self._store[key] = _StoredEntry(
            value=value,
            stored_at=self._clock(),
            ttl_seconds=ttl,
            stale_max_age_seconds=stale_max,
        )

    def get(self, key: str, *, allow_stale: bool = False) -> CacheLookup[T] | None:
        entry = self._store.get(key)
        if entry is None:
            return None

        age = max(0.0, self._clock() - entry.stored_at)
        if age < entry.ttl_seconds:
            return CacheLookup(
                value=entry.value,
                is_fresh=True,
                is_stale=False,
                age_seconds=age,
            )

        if allow_stale and age <= entry.stale_max_age_seconds:
            return CacheLookup(
                value=entry.value,
                is_fresh=False,
                is_stale=True,
                age_seconds=age,
            )

        if age > entry.stale_max_age_seconds:
            self._store.pop(key, None)
        return None

    def invalidate(self, key: str) -> None:
        self._store.pop(key, None)

    def clear(self) -> None:
        self._store.clear()
