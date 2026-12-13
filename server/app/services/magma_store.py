"""Penyimpanan persisten di server untuk bearer token MAGMA dan snapshot data asli."""

import json
from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
from pathlib import Path
from typing import Any

from app.schemas.magma import MagmaStatusItem


def parse_magma_expiry(raw: str | None) -> datetime | None:
    """Mengurai format `expired_at` dari respons login MAGMA (mis. `2028-04-09 00:00:00`)."""
    if not raw or not isinstance(raw, str):
        return None
    text = raw.strip()
    if not text:
        return None
    for candidate in (text, text.replace(" ", "T")):
        try:
            parsed = datetime.fromisoformat(candidate.replace("Z", "+00:00"))
            return parsed if parsed.tzinfo else parsed.replace(tzinfo=UTC)
        except ValueError:
            continue
    return None


@dataclass(frozen=True)
class StoredMagmaToken:
    token: str
    fetched_at: datetime
    expired_at: datetime | None = None
    days_remaining: int | None = None

    def is_valid(self, *, now: datetime | None = None, margin_seconds: int = 60) -> bool:
        if not self.token:
            return False
        current = now or datetime.now(UTC)
        if self.expired_at is None:
            return True
        return current < (self.expired_at - timedelta(seconds=margin_seconds))


class MagmaTokenStore:
    """Menyimpan bearer token MAGMA secara persisten di disk server (JANGAN di-commit ke git)."""

    def __init__(self, path: str | Path) -> None:
        self._path = Path(path)

    @property
    def path(self) -> Path:
        return self._path

    def load(self, *, now: datetime | None = None) -> StoredMagmaToken | None:
        if not self._path.exists():
            return None
        try:
            raw: dict[str, Any] = json.loads(self._path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            return None
        token = raw.get("token")
        if not isinstance(token, str) or not token.strip():
            return None
        fetched_at = parse_magma_expiry(raw.get("fetched_at")) or datetime.now(UTC)
        expired_at = parse_magma_expiry(raw.get("expired_at"))
        days_raw = raw.get("days_remaining")
        days_remaining = int(days_raw) if isinstance(days_raw, int) else None
        stored = StoredMagmaToken(
            token=token.strip(),
            fetched_at=fetched_at,
            expired_at=expired_at,
            days_remaining=days_remaining,
        )
        return stored if stored.is_valid(now=now) else None

    def save(self, stored: StoredMagmaToken) -> None:
        self._path.parent.mkdir(parents=True, exist_ok=True)
        payload = {
            "token": stored.token,
            "fetched_at": stored.fetched_at.astimezone(UTC).isoformat(),
            "expired_at": stored.expired_at.astimezone(UTC).isoformat()
            if stored.expired_at
            else None,
            "days_remaining": stored.days_remaining,
        }
        self._path.write_text(json.dumps(payload, indent=2), encoding="utf-8")


@dataclass(frozen=True)
class StoredMagmaSnapshot:
    fetched_at: datetime
    source_path: str
    items: list[MagmaStatusItem]


class MagmaSnapshotStore:
    """Menyimpan snapshot data asli MAGMA beserta `fetched_at` asli untuk mode fallback demo."""

    def __init__(self, path: str | Path) -> None:
        self._path = Path(path)

    @property
    def path(self) -> Path:
        return self._path

    def save(
        self,
        *,
        fetched_at: datetime,
        source_path: str,
        items: list[MagmaStatusItem],
    ) -> None:
        self._path.parent.mkdir(parents=True, exist_ok=True)
        payload = {
            "fetched_at": fetched_at.astimezone(UTC).isoformat(),
            "source_path": source_path,
            "items": [item.model_dump(mode="json") for item in items],
        }
        self._path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")

    def load(self) -> StoredMagmaSnapshot | None:
        if not self._path.exists():
            return None
        try:
            raw: dict[str, Any] = json.loads(self._path.read_text(encoding="utf-8"))
            fetched_at = parse_magma_expiry(raw.get("fetched_at"))
            if fetched_at is None:
                return None
            source_path = str(raw.get("source_path") or "")
            raw_items = raw.get("items") or []
            items = [MagmaStatusItem.model_validate(entry) for entry in raw_items]
        except (OSError, json.JSONDecodeError, ValueError):
            return None
        return StoredMagmaSnapshot(
            fetched_at=fetched_at,
            source_path=source_path,
            items=items,
        )
