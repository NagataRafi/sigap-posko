"""Endpoint titik kumpul (/points), unggah foto aman, dan laporan kondisi (/points/{id}/reports)."""

import uuid
from datetime import UTC, datetime
from pathlib import Path

from fastapi import APIRouter, Depends, File, Query, Request, UploadFile, status
from geoalchemy2 import Geography
from geoalchemy2.functions import ST_Distance, ST_DWithin
from sqlalchemy import cast, func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.api.deps import (
    AuthenticatedUser,
    get_client_ip,
    get_current_user,
    get_endpoint_rate_limiter,
    get_optional_db_session,
    raise_if_rate_limited,
)
from app.core.config import Settings, get_settings
from app.core.errors import AppError
from app.models.assembly_point import AssemblyPoint
from app.models.enums import PointCategory, PointReportStatus, PointReportType, PointStatus
from app.models.point_photo import PointPhoto
from app.models.point_report import PointReport
from app.schemas.common import Coordinates
from app.schemas.point import (
    STATUS_LABELS,
    AssemblyPointCreateRequest,
    AssemblyPointDetail,
    AssemblyPointListResponse,
    AssemblyPointSummary,
    CapacityByStatus,
    PointPhotoResponse,
    PointReportCreateRequest,
    PointReportResponse,
    PublicPointStatus,
    StatusCapacitySummary,
)
from app.services.endpoint_rate_limiter import EndpointRateLimitPolicy
from app.services.image_upload import validate_and_reencode_image

router = APIRouter(prefix="/points", tags=["Points"])

BALAI_DESA_ID = uuid.UUID("22222222-2222-4222-8222-222222222201")
LAPANGAN_SMPN2_ID = uuid.UUID("22222222-2222-4222-8222-222222222202")
BALAI_DESA_KLATEN_ID = uuid.UUID("22222222-2222-4222-8222-222222222203")
DEMO_WARGA_ID = uuid.UUID("11111111-1111-4111-8111-111111111101")
DEMO_VALIDATOR_ID = uuid.UUID("11111111-1111-4111-8111-111111111102")
DEMO_REPORT_SLEMAN_ID = uuid.UUID("66666666-6666-4666-8666-666666666601")
DEMO_REPORT_KLATEN_ID = uuid.UUID("66666666-6666-4666-8666-666666666602")


def get_stub_points() -> dict[uuid.UUID, AssemblyPointDetail]:
    """Menyediakan fixture stub selaras dengan data seed kerangka."""
    seeded_at = datetime(2026, 12, 8, 8, 0, tzinfo=UTC)
    return {
        BALAI_DESA_ID: AssemblyPointDetail(
            id=BALAI_DESA_ID,
            name="Balai Desa Pakembinangun",
            description=(
                "Titik kumpul terverifikasi relawan dengan pendopo luas, air bersih, dan MCK."
            ),
            status=PointStatus.VERIFIED_VOLUNTEER,
            status_label=STATUS_LABELS[PointStatus.VERIFIED_VOLUNTEER],
            category=PointCategory.BALAI_DESA,
            capacity=350,
            has_water=True,
            has_sanitation=True,
            is_disability_accessible=True,
            address="Jl. Kaliurang KM 17, Pakembinangun, Pakem, Sleman",
            region_code="34.04",
            region_name="Kabupaten Sleman, DI Yogyakarta",
            coordinates=Coordinates(lat=-7.665, lng=110.42),
            distance_km=0.8,
            created_by=DEMO_VALIDATOR_ID,
            verified_by=DEMO_VALIDATOR_ID,
            verified_at=seeded_at,
            created_at=seeded_at,
            photos=[],
        ),
        LAPANGAN_SMPN2_ID: AssemblyPointDetail(
            id=LAPANGAN_SMPN2_ID,
            name="Lapangan SMPN 2 Pakem",
            description="Usulan komunitas warga untuk titik kumpul terbuka sementara.",
            status=PointStatus.COMMUNITY,
            status_label=STATUS_LABELS[PointStatus.COMMUNITY],
            category=PointCategory.LAPANGAN,
            capacity=200,
            has_water=True,
            has_sanitation=False,
            is_disability_accessible=False,
            address="Pakembinangun, Pakem, Sleman",
            region_code="34.04",
            region_name="Kabupaten Sleman, DI Yogyakarta",
            coordinates=Coordinates(lat=-7.6695, lng=110.4175),
            distance_km=1.2,
            created_by=DEMO_WARGA_ID,
            verified_by=None,
            verified_at=None,
            created_at=seeded_at,
            photos=[],
        ),
        BALAI_DESA_KLATEN_ID: AssemblyPointDetail(
            id=BALAI_DESA_KLATEN_ID,
            name="Balai Desa Balerante",
            description=(
                "Usulan komunitas di luar wilayah Sleman untuk pengujian cakupan validator."
            ),
            status=PointStatus.COMMUNITY,
            status_label=STATUS_LABELS[PointStatus.COMMUNITY],
            category=PointCategory.BALAI_DESA,
            capacity=180,
            has_water=True,
            has_sanitation=True,
            is_disability_accessible=True,
            address="Balerante, Kemalang, Klaten",
            region_code="33.10",
            region_name="Kabupaten Klaten, Jawa Tengah",
            coordinates=Coordinates(lat=-7.588, lng=110.471),
            distance_km=6.5,
            created_by=DEMO_WARGA_ID,
            verified_by=None,
            verified_at=None,
            created_at=seeded_at,
            photos=[],
        ),
    }


def get_stub_reports() -> list[PointReportResponse]:
    """Menyediakan fixture stub laporan kondisi titik di dua wilayah berbeda."""
    seeded_at = datetime(2026, 12, 8, 8, 30, tzinfo=UTC)
    return [
        PointReportResponse(
            id=DEMO_REPORT_SLEMAN_ID,
            point_id=BALAI_DESA_ID,
            point_region_code="34.04",
            reporter_id=DEMO_WARGA_ID,
            type=PointReportType.SIGN_FADED,
            note="Papan petunjuk jalur evakuasi di pertigaan utara mulai pudar.",
            photo=None,
            status=PointReportStatus.OPEN,
            created_at=seeded_at,
            resolved_at=None,
        ),
        PointReportResponse(
            id=DEMO_REPORT_KLATEN_ID,
            point_id=BALAI_DESA_KLATEN_ID,
            point_region_code="33.10",
            reporter_id=DEMO_WARGA_ID,
            type=PointReportType.ROUTE_BLOCKED,
            note="Pohon tumbang menutup sebagian jalan desa menuju balai desa.",
            photo=None,
            status=PointReportStatus.OPEN,
            created_at=seeded_at,
            resolved_at=None,
        ),
    ]


def _photo_to_response(photo: PointPhoto) -> PointPhotoResponse:
    mime = "image/png" if photo.content_type == "image/png" else "image/jpeg"
    return PointPhotoResponse(
        id=photo.id,
        point_id=photo.point_id,
        content_type=mime,
        size_bytes=photo.size_bytes,
        width=photo.width,
        height=photo.height,
        url=f"/uploads/{photo.storage_key}",
        created_at=photo.created_at,
    )


def _point_to_summary(
    pt: AssemblyPoint, lat: float, lng: float, distance_km: float | None = None
) -> AssemblyPointSummary:
    return AssemblyPointSummary(
        id=pt.id,
        name=pt.name,
        status=pt.status,
        status_label=STATUS_LABELS[pt.status],
        category=pt.category,
        capacity=pt.capacity,
        has_water=pt.has_water,
        has_sanitation=pt.has_sanitation,
        is_disability_accessible=pt.is_disability_accessible,
        address=pt.address,
        region_code=pt.region_code,
        region_name=pt.region_name,
        coordinates=Coordinates(lat=lat, lng=lng),
        distance_km=round(distance_km, 3) if distance_km is not None else None,
        verified_at=pt.verified_at,
        created_at=pt.created_at,
    )


@router.get("", response_model=AssemblyPointListResponse, operation_id="listAssemblyPoints")
async def list_points(
    lat: float | None = Query(default=None, ge=-90.0, le=90.0),
    lng: float | None = Query(default=None, ge=-180.0, le=180.0),
    radius_km: float = Query(default=10.0, ge=0.1, le=100.0),
    point_status: PublicPointStatus | None = Query(default=None, alias="status"),
    accessible_only: bool = Query(default=False),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> AssemblyPointListResponse:
    """Daftar titik kumpul dengan ringkasan kapasitas terpisah per status."""
    if session is not None:
        lat_col = func.ST_Y(func.geometry(AssemblyPoint.location)).label("lat")
        lng_col = func.ST_X(func.geometry(AssemblyPoint.location)).label("lng")

        if lat is not None and lng is not None:
            origin = cast(func.ST_SetSRID(func.ST_MakePoint(lng, lat), 4326), Geography)
            dist_col = (ST_Distance(AssemblyPoint.location, origin) / 1000.0).label("distance_km")
            stmt = select(AssemblyPoint, lat_col, lng_col, dist_col).where(
                ST_DWithin(AssemblyPoint.location, origin, radius_km * 1000.0)
            )
        else:
            stmt = select(
                AssemblyPoint, lat_col, lng_col, func.cast(None, type_=None).label("distance_km")
            )

        stmt = stmt.where(
            AssemblyPoint.status.in_([PointStatus.COMMUNITY, PointStatus.VERIFIED_VOLUNTEER])
        )
        if point_status is not None:
            stmt = stmt.where(AssemblyPoint.status == PointStatus(point_status))
        if accessible_only:
            stmt = stmt.where(AssemblyPoint.is_disability_accessible.is_(True))

        rows = (await session.execute(stmt)).all()
        summaries = [
            _point_to_summary(
                row.AssemblyPoint,
                float(row.lat),
                float(row.lng),
                float(row.distance_km) if row.distance_km is not None else None,
            )
            for row in rows
        ]
        community_pts = [s for s in summaries if s.status == PointStatus.COMMUNITY]
        verified_pts = [s for s in summaries if s.status == PointStatus.VERIFIED_VOLUNTEER]
        return AssemblyPointListResponse(
            items=summaries,
            summary_by_status=CapacityByStatus(
                community=StatusCapacitySummary(
                    count=len(community_pts),
                    total_capacity=sum(pt.capacity for pt in community_pts),
                ),
                verified_volunteer=StatusCapacitySummary(
                    count=len(verified_pts),
                    total_capacity=sum(pt.capacity for pt in verified_pts),
                ),
            ),
        )

    all_points = list(get_stub_points().values())
    filtered = all_points
    if point_status is not None:
        filtered = [pt for pt in filtered if pt.status.value == point_status]
    if accessible_only:
        filtered = [pt for pt in filtered if pt.is_disability_accessible]

    community_pts_stub = [pt for pt in filtered if pt.status == PointStatus.COMMUNITY]
    verified_pts_stub = [pt for pt in filtered if pt.status == PointStatus.VERIFIED_VOLUNTEER]

    summaries = [
        AssemblyPointSummary.model_validate(
            pt.model_dump(exclude={"description", "created_by", "verified_by", "photos"})
        )
        for pt in filtered
    ]

    return AssemblyPointListResponse(
        items=summaries,
        summary_by_status=CapacityByStatus(
            community=StatusCapacitySummary(
                count=len(community_pts_stub),
                total_capacity=sum(pt.capacity for pt in community_pts_stub),
            ),
            verified_volunteer=StatusCapacitySummary(
                count=len(verified_pts_stub),
                total_capacity=sum(pt.capacity for pt in verified_pts_stub),
            ),
        ),
    )


@router.get("/{point_id}", response_model=AssemblyPointDetail, operation_id="getAssemblyPoint")
async def get_point(
    point_id: uuid.UUID,
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> AssemblyPointDetail:
    """Detail satu titik kumpul."""
    if session is not None:
        stmt = (
            select(
                AssemblyPoint,
                func.ST_Y(func.geometry(AssemblyPoint.location)).label("lat"),
                func.ST_X(func.geometry(AssemblyPoint.location)).label("lng"),
            )
            .options(selectinload(AssemblyPoint.photos))
            .where(AssemblyPoint.id == point_id)
        )
        row = (await session.execute(stmt)).first()
        if row is None:
            raise AppError(
                status_code=status.HTTP_404_NOT_FOUND,
                code="POINT_NOT_FOUND",
                message=f"Titik kumpul dengan id '{point_id}' tidak ditemukan.",
            )
        pt = row.AssemblyPoint
        return AssemblyPointDetail(
            id=pt.id,
            name=pt.name,
            description=pt.description,
            status=pt.status,
            status_label=STATUS_LABELS[pt.status],
            category=pt.category,
            capacity=pt.capacity,
            has_water=pt.has_water,
            has_sanitation=pt.has_sanitation,
            is_disability_accessible=pt.is_disability_accessible,
            address=pt.address,
            region_code=pt.region_code,
            region_name=pt.region_name,
            coordinates=Coordinates(lat=float(row.lat), lng=float(row.lng)),
            distance_km=None,
            created_by=pt.created_by,
            verified_by=pt.verified_by,
            verified_at=pt.verified_at,
            created_at=pt.created_at,
            photos=[_photo_to_response(ph) for ph in pt.photos],
        )

    point = get_stub_points().get(point_id)
    if point is None:
        raise AppError(
            status_code=status.HTTP_404_NOT_FOUND,
            code="POINT_NOT_FOUND",
            message=f"Titik kumpul dengan id '{point_id}' tidak ditemukan.",
        )
    return point


@router.post(
    "",
    response_model=AssemblyPointDetail,
    status_code=status.HTTP_201_CREATED,
    operation_id="createAssemblyPoint",
)
async def create_point(
    payload: AssemblyPointCreateRequest,
    user: AuthenticatedUser = Depends(get_current_user),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> AssemblyPointDetail:
    """Usulan titik kumpul baru; status awal selalu dipaksa `community`."""
    if session is not None:
        new_pt = AssemblyPoint(
            id=uuid.uuid4(),
            name=payload.name,
            description=payload.description,
            status=PointStatus.COMMUNITY,
            category=payload.category,
            capacity=payload.capacity,
            has_water=payload.has_water,
            has_sanitation=payload.has_sanitation,
            is_disability_accessible=payload.is_disability_accessible,
            address=payload.address,
            region_code=payload.region_code,
            region_name=payload.region_name,
            location=f"SRID=4326;POINT({payload.coordinates.lng} {payload.coordinates.lat})",
            created_by=user.id,
        )
        session.add(new_pt)
        await session.commit()
        await session.refresh(new_pt)
        return AssemblyPointDetail(
            id=new_pt.id,
            name=new_pt.name,
            description=new_pt.description,
            status=new_pt.status,
            status_label=STATUS_LABELS[new_pt.status],
            category=new_pt.category,
            capacity=new_pt.capacity,
            has_water=new_pt.has_water,
            has_sanitation=new_pt.has_sanitation,
            is_disability_accessible=new_pt.is_disability_accessible,
            address=new_pt.address,
            region_code=new_pt.region_code,
            region_name=new_pt.region_name,
            coordinates=payload.coordinates,
            distance_km=None,
            created_by=new_pt.created_by,
            verified_by=None,
            verified_at=None,
            created_at=new_pt.created_at,
            photos=[],
        )

    now = datetime.now(UTC)
    return AssemblyPointDetail(
        id=uuid.uuid4(),
        name=payload.name,
        description=payload.description,
        status=PointStatus.COMMUNITY,
        status_label=STATUS_LABELS[PointStatus.COMMUNITY],
        category=payload.category,
        capacity=payload.capacity,
        has_water=payload.has_water,
        has_sanitation=payload.has_sanitation,
        is_disability_accessible=payload.is_disability_accessible,
        address=payload.address,
        region_code=payload.region_code,
        region_name=payload.region_name,
        coordinates=payload.coordinates,
        distance_km=None,
        created_by=user.id,
        verified_by=None,
        verified_at=None,
        created_at=now,
        photos=[],
    )


@router.post(
    "/{point_id}/photos",
    response_model=PointPhotoResponse,
    status_code=status.HTTP_201_CREATED,
    operation_id="uploadPointPhoto",
)
async def upload_point_photo(
    point_id: uuid.UUID,
    request: Request,
    file: UploadFile = File(...),
    user: AuthenticatedUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
    rate_limiter: EndpointRateLimitPolicy = Depends(get_endpoint_rate_limiter),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> PointPhotoResponse:
    """Memvalidasi JPEG/PNG, batas ukuran, batas laju per IP/akun, dan encode ulang gambar."""
    client_ip = get_client_ip(request)
    raise_if_rate_limited(
        lambda: rate_limiter.check_upload_photo(client_ip=client_ip, account_id=str(user.id))
    )

    if session is not None:
        exists = await session.scalar(select(AssemblyPoint.id).where(AssemblyPoint.id == point_id))
        if exists is None:
            raise AppError(
                status_code=status.HTTP_404_NOT_FOUND,
                code="POINT_NOT_FOUND",
                message=f"Titik kumpul dengan id '{point_id}' tidak ditemukan.",
            )
    elif point_id not in get_stub_points():
        raise AppError(
            status_code=status.HTTP_404_NOT_FOUND,
            code="POINT_NOT_FOUND",
            message=f"Titik kumpul dengan id '{point_id}' tidak ditemukan.",
        )

    raw_bytes = await file.read(settings.upload_max_bytes + 1)
    reencoded = validate_and_reencode_image(
        raw_bytes,
        max_bytes=settings.upload_max_bytes,
        max_dimension=settings.upload_max_dimension,
    )

    photo_id = uuid.uuid4()
    storage_key = f"{point_id}/{photo_id}{reencoded.extension}"

    if session is not None:
        target_path = Path(settings.upload_dir) / storage_key
        target_path.parent.mkdir(parents=True, exist_ok=True)
        target_path.write_bytes(reencoded.data)

        photo_row = PointPhoto(
            id=photo_id,
            point_id=point_id,
            uploaded_by=user.id,
            storage_key=storage_key,
            content_type=reencoded.content_type,
            size_bytes=reencoded.size_bytes,
            width=reencoded.width,
            height=reencoded.height,
        )
        session.add(photo_row)
        await session.commit()
        await session.refresh(photo_row)
        return _photo_to_response(photo_row)

    return PointPhotoResponse(
        id=photo_id,
        point_id=point_id,
        content_type=reencoded.content_type,
        size_bytes=reencoded.size_bytes,
        width=reencoded.width,
        height=reencoded.height,
        url=f"/uploads/{storage_key}",
        created_at=datetime.now(UTC),
    )


@router.post(
    "/{point_id}/reports",
    response_model=PointReportResponse,
    status_code=status.HTTP_201_CREATED,
    operation_id="createPointReport",
)
async def create_point_report(
    point_id: uuid.UUID,
    payload: PointReportCreateRequest,
    request: Request,
    user: AuthenticatedUser = Depends(get_current_user),
    rate_limiter: EndpointRateLimitPolicy = Depends(get_endpoint_rate_limiter),
    session: AsyncSession | None = Depends(get_optional_db_session),
) -> PointReportResponse:
    """Pengiriman laporan kondisi titik kumpul oleh warga (status awal `open`)."""
    client_ip = get_client_ip(request)
    raise_if_rate_limited(
        lambda: rate_limiter.check_report(client_ip=client_ip, account_id=str(user.id))
    )

    if session is not None:
        pt = await session.scalar(select(AssemblyPoint).where(AssemblyPoint.id == point_id))
        if pt is None:
            raise AppError(
                status_code=status.HTTP_404_NOT_FOUND,
                code="POINT_NOT_FOUND",
                message=f"Titik kumpul dengan id '{point_id}' tidak ditemukan.",
            )
        report = PointReport(
            id=uuid.uuid4(),
            point_id=point_id,
            reporter_id=user.id,
            type=payload.type,
            status=PointReportStatus.OPEN,
            note=payload.note,
            photo_url=payload.photo,
        )
        session.add(report)
        await session.commit()
        await session.refresh(report)
        return PointReportResponse(
            id=report.id,
            point_id=report.point_id,
            point_region_code=pt.region_code,
            reporter_id=report.reporter_id,
            type=report.type,
            note=report.note,
            photo=report.photo_url,
            status=report.status,
            created_at=report.created_at,
            resolved_at=report.resolved_at,
        )

    point = get_stub_points().get(point_id)
    if point is None:
        raise AppError(
            status_code=status.HTTP_404_NOT_FOUND,
            code="POINT_NOT_FOUND",
            message=f"Titik kumpul dengan id '{point_id}' tidak ditemukan.",
        )

    return PointReportResponse(
        id=uuid.uuid4(),
        point_id=point_id,
        point_region_code=point.region_code,
        reporter_id=user.id,
        type=payload.type,
        note=payload.note,
        photo=payload.photo,
        status=PointReportStatus.OPEN,
        created_at=datetime.now(UTC),
        resolved_at=None,
    )
