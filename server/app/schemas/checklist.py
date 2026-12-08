"""Skema daftar periksa kesiapsiagaan dari file JSON statis."""

from typing import Literal

from pydantic import BaseModel


class ChecklistItem(BaseModel):
    id: str
    label: str
    priority: Literal["wajib", "dianjurkan"]
    vulnerable_tags: list[str]


class ChecklistGroup(BaseModel):
    hazard: str
    level: str
    title: str
    items: list[ChecklistItem]


class ChecklistResponse(BaseModel):
    disclaimer: str
    groups: list[ChecklistGroup]
