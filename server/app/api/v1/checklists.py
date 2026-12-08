"""Endpoint daftar periksa kesiapsiagaan dari file JSON statis."""

from fastapi import APIRouter, Query

from app.schemas.checklist import ChecklistResponse
from app.services.checklist_loader import query_checklists

router = APIRouter(tags=["Checklists"])


@router.get("/checklists", response_model=ChecklistResponse, operation_id="getChecklists")
async def get_checklists(
    hazard: str | None = Query(default=None),
    level: str | None = Query(default=None),
    vulnerable: str | None = Query(default=None),
) -> ChecklistResponse:
    """Mengembalikan checklist kesiapsiagaan dari berkas JSON statis."""
    return query_checklists(hazard=hazard, level=level, vulnerable=vulnerable)
