"""Pemuat daftar periksa kesiapsiagaan dari berkas JSON statis."""

import json
from functools import lru_cache
from pathlib import Path

from app.schemas.checklist import ChecklistGroup, ChecklistResponse

DATA_FILE = Path(__file__).resolve().parent.parent / "data" / "checklists.json"


@lru_cache
def _load_raw_checklists() -> ChecklistResponse:
    with DATA_FILE.open("r", encoding="utf-8") as handle:
        payload = json.load(handle)
    return ChecklistResponse.model_validate(payload)


def query_checklists(
    *,
    hazard: str | None = None,
    level: str | None = None,
    vulnerable: str | None = None,
) -> ChecklistResponse:
    """Memfilter daftar periksa statis berdasarkan ancaman, level, dan kelompok rentan."""
    data = _load_raw_checklists()
    hazard_norm = hazard.strip().lower() if hazard else None
    level_norm = level.strip().lower() if level else None
    vulnerable_tags = (
        {tag.strip().lower() for tag in vulnerable.split(",") if tag.strip()}
        if vulnerable
        else set()
    )

    filtered_groups: list[ChecklistGroup] = []
    for group in data.groups:
        if hazard_norm and group.hazard.lower() != hazard_norm:
            continue
        if level_norm and group.level.lower() != level_norm:
            continue

        items = group.items
        if vulnerable_tags:
            items = [
                item
                for item in items
                if not item.vulnerable_tags
                or bool(vulnerable_tags.intersection(t.lower() for t in item.vulnerable_tags))
            ]

        filtered_groups.append(group.model_copy(update={"items": items}))

    return ChecklistResponse(disclaimer=data.disclaimer, groups=filtered_groups)
