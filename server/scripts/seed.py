"""Skrip seed idempoten untuk data contoh awal SIGAP-Posko (kontrak v2).

Mengisi:
- Akun demo: warga, validator, dan admin (admin dibaca dari env atau default lokal;
  bukan lewat API registrasi publik)
- Cakupan wilayah (`validator_scope`) untuk validator demo (Kabupaten Sleman, `34.04`)
- Titik kumpul contoh di dalam wilayah Sleman (`34.04`) & luar wilayah Klaten (`33.10`)
- Riwayat audit awal dengan 6 item checklist wajib v2
- Contoh pengajuan validator (`validator_requests`) dan laporan kondisi (`point_reports`)
- Posko Siaga Pakembinangun (logistik & jadwal piket)

Jalankan dari direktori `server/`:
    python -m scripts.seed
"""

import asyncio
import os
import uuid
from datetime import UTC, datetime

from app.core.security import hash_password
from app.db.session import AsyncSessionLocal
from app.models.assembly_point import AssemblyPoint
from app.models.enums import (
    PointCategory,
    PointReportStatus,
    PointReportType,
    PointStatus,
    StockStatus,
    UserRole,
    ValidationAction,
    ValidatorRequestStatus,
)
from app.models.point_report import PointReport
from app.models.posko import Posko, PoskoLogistic, PoskoShift
from app.models.user import User
from app.models.validation_log import ValidationLog
from app.models.validator_request import ValidatorRequest
from app.models.validator_scope import ValidatorScope
from geoalchemy2.elements import WKTElement
from sqlalchemy import select

DEMO_WARGA_ID = uuid.UUID("11111111-1111-4111-8111-111111111101")
DEMO_VALIDATOR_ID = uuid.UUID("11111111-1111-4111-8111-111111111102")
DEMO_ADMIN_ID = uuid.UUID("11111111-1111-4111-8111-111111111103")
DEMO_VALIDATOR_SCOPE_ID = uuid.UUID("11111111-1111-4111-8111-111111111201")

BALAI_DESA_ID = uuid.UUID("22222222-2222-4222-8222-222222222201")
LAPANGAN_SMPN2_ID = uuid.UUID("22222222-2222-4222-8222-222222222202")
BALAI_DESA_KLATEN_ID = uuid.UUID("22222222-2222-4222-8222-222222222203")
AUDIT_LOG_ID = uuid.UUID("33333333-3333-4333-8333-333333333301")
DEMO_POSKO_ID = uuid.UUID("44444444-4444-4444-8444-444444444401")
DEMO_VALIDATOR_REQUEST_ID = uuid.UUID("55555555-5555-4555-8555-555555555501")
DEMO_REPORT_SLEMAN_ID = uuid.UUID("66666666-6666-4666-8666-666666666601")

DEMO_PASSWORD = "DemoPassword123!"
SLEMAN_REGION_CODE = "34.04"
SLEMAN_REGION_NAME = "Kabupaten Sleman, DI Yogyakarta"
KLATEN_REGION_CODE = "33.10"
KLATEN_REGION_NAME = "Kabupaten Klaten, Jawa Tengah"


async def seed() -> None:
    """Memasukkan data contoh awal secara idempoten."""
    seeded_at = datetime(2026, 12, 8, 8, 0, tzinfo=UTC)
    admin_email = os.getenv("SEED_ADMIN_EMAIL", "admin@sigap-posko.org")
    admin_password = os.getenv("SEED_ADMIN_PASSWORD", DEMO_PASSWORD)

    async with AsyncSessionLocal() as session:
        demo_users = [
            (
                DEMO_WARGA_ID,
                "warga@sigap-posko.org",
                "Warga Pakem (Demo)",
                UserRole.WARGA,
                DEMO_PASSWORD,
            ),
            (
                DEMO_VALIDATOR_ID,
                "validator@sigap-posko.org",
                "Relawan Validator Sleman (Demo)",
                UserRole.VALIDATOR,
                DEMO_PASSWORD,
            ),
            (
                DEMO_ADMIN_ID,
                admin_email,
                "Admin Posko (Demo)",
                UserRole.ADMIN,
                admin_password,
            ),
        ]
        for uid, email, full_name, role, raw_password in demo_users:
            existing = await session.get(User, uid)
            if existing is None:
                session.add(
                    User(
                        id=uid,
                        email=email,
                        full_name=full_name,
                        password_hash=hash_password(raw_password),
                        role=role,
                        is_active=True,
                    )
                )

        await session.flush()

        # Cakupan wilayah validator demo (Kabupaten Sleman, 34.04)
        existing_scope = (
            await session.execute(
                select(ValidatorScope).where(
                    ValidatorScope.user_id == DEMO_VALIDATOR_ID,
                    ValidatorScope.region_code == SLEMAN_REGION_CODE,
                )
            )
        ).scalar_one_or_none()
        if existing_scope is None:
            session.add(
                ValidatorScope(
                    id=DEMO_VALIDATOR_SCOPE_ID,
                    user_id=DEMO_VALIDATOR_ID,
                    region_code=SLEMAN_REGION_CODE,
                    region_name=SLEMAN_REGION_NAME,
                )
            )

        if await session.get(AssemblyPoint, BALAI_DESA_ID) is None:
            session.add(
                AssemblyPoint(
                    id=BALAI_DESA_ID,
                    name="Balai Desa Pakembinangun",
                    description=(
                        "Titik kumpul terverifikasi relawan dengan pendopo luas, "
                        "air bersih, MCK, dan jalur landai untuk akses disabilitas."
                    ),
                    status=PointStatus.VERIFIED_VOLUNTEER,
                    category=PointCategory.BALAI_DESA,
                    capacity=350,
                    has_water=True,
                    has_sanitation=True,
                    is_disability_accessible=True,
                    address="Jl. Kaliurang KM 17, Pakembinangun, Pakem, Sleman",
                    region_code=SLEMAN_REGION_CODE,
                    region_name=SLEMAN_REGION_NAME,
                    location=WKTElement("POINT(110.42 -7.665)", srid=4326),
                    created_by=DEMO_VALIDATOR_ID,
                    verified_by=DEMO_VALIDATOR_ID,
                    verified_at=seeded_at,
                )
            )

        if await session.get(AssemblyPoint, LAPANGAN_SMPN2_ID) is None:
            session.add(
                AssemblyPoint(
                    id=LAPANGAN_SMPN2_ID,
                    name="Lapangan SMPN 2 Pakem",
                    description="Usulan komunitas warga untuk titik kumpul terbuka sementara.",
                    status=PointStatus.COMMUNITY,
                    category=PointCategory.LAPANGAN,
                    capacity=200,
                    has_water=True,
                    has_sanitation=False,
                    is_disability_accessible=False,
                    address="Pakembinangun, Pakem, Sleman",
                    region_code=SLEMAN_REGION_CODE,
                    region_name=SLEMAN_REGION_NAME,
                    location=WKTElement("POINT(110.4175 -7.6695)", srid=4326),
                    created_by=DEMO_WARGA_ID,
                    verified_by=None,
                    verified_at=None,
                )
            )

        if await session.get(AssemblyPoint, BALAI_DESA_KLATEN_ID) is None:
            session.add(
                AssemblyPoint(
                    id=BALAI_DESA_KLATEN_ID,
                    name="Balai Desa Balerante",
                    description=(
                        "Usulan komunitas di wilayah Klaten untuk pengujian pembatasan wilayah."
                    ),
                    status=PointStatus.COMMUNITY,
                    category=PointCategory.BALAI_DESA,
                    capacity=180,
                    has_water=True,
                    has_sanitation=True,
                    is_disability_accessible=True,
                    address="Balerante, Kemalang, Klaten",
                    region_code=KLATEN_REGION_CODE,
                    region_name=KLATEN_REGION_NAME,
                    location=WKTElement("POINT(110.471 -7.588)", srid=4326),
                    created_by=DEMO_WARGA_ID,
                    verified_by=None,
                    verified_at=None,
                )
            )

        await session.flush()

        if await session.get(ValidationLog, AUDIT_LOG_ID) is None:
            session.add(
                ValidationLog(
                    id=AUDIT_LOG_ID,
                    point_id=BALAI_DESA_ID,
                    validator_id=DEMO_VALIDATOR_ID,
                    action=ValidationAction.APPROVE,
                    previous_status=PointStatus.COMMUNITY,
                    new_status=PointStatus.VERIFIED_VOLUNTEER,
                    reason="Verifikasi fisik lapangan selesai: seluruh 6 item checklist terisi.",
                    checklist_snapshot={
                        "capacity_ok": True,
                        "water_ok": True,
                        "toilet_ok": True,
                        "disability_access_ok": True,
                        "fire_protection_ok": True,
                        "hazard_distance_ok": True,
                    },
                )
            )

        if await session.get(ValidatorRequest, DEMO_VALIDATOR_REQUEST_ID) is None:
            session.add(
                ValidatorRequest(
                    id=DEMO_VALIDATOR_REQUEST_ID,
                    user_id=DEMO_WARGA_ID,
                    region_code=SLEMAN_REGION_CODE,
                    region_name=SLEMAN_REGION_NAME,
                    organization="FPRB Pakembinangun",
                    document_proof_url="https://docs.sigap-posko.local/surat-tugas-demo.pdf",
                    notes="Surat tugas relawan desa siaga bencana.",
                    status=ValidatorRequestStatus.PENDING,
                )
            )

        if await session.get(PointReport, DEMO_REPORT_SLEMAN_ID) is None:
            session.add(
                PointReport(
                    id=DEMO_REPORT_SLEMAN_ID,
                    point_id=BALAI_DESA_ID,
                    reporter_id=DEMO_WARGA_ID,
                    type=PointReportType.SIGN_FADED,
                    status=PointReportStatus.OPEN,
                    note="Papan petunjuk jalur evakuasi di pertigaan utara mulai pudar.",
                    photo_url=None,
                )
            )

        if await session.get(Posko, DEMO_POSKO_ID) is None:
            session.add(
                Posko(
                    id=DEMO_POSKO_ID,
                    assembly_point_id=BALAI_DESA_ID,
                    name="Posko Siaga Pakembinangun",
                    region="Kecamatan Pakem, Kabupaten Sleman",
                    contact_phone=None,
                    is_active=True,
                )
            )
            await session.flush()

        existing_logistics = (
            (
                await session.execute(
                    select(PoskoLogistic.item_code).where(PoskoLogistic.posko_id == DEMO_POSKO_ID)
                )
            )
            .scalars()
            .all()
        )
        existing_codes = set(existing_logistics)

        default_logistics = [
            ("MASKER_N95", "Masker Abu Vulkanik / N95", "kesehatan", 250, "pcs", StockStatus.AMAN),
            ("AIR_BERSIH", "Air Bersih Galon", "konsumsi", 18, "galon", StockStatus.MENIPIS),
            ("OBAT_DASAR", "Paket P3K & Obat Dasar", "kesehatan", 10, "paket", StockStatus.AMAN),
            ("RADIO_HT", "Alat Komunikasi HT", "komunikasi", 6, "unit", StockStatus.AMAN),
        ]
        for code, name, category, qty, unit, stock_status in default_logistics:
            if code not in existing_codes:
                session.add(
                    PoskoLogistic(
                        posko_id=DEMO_POSKO_ID,
                        item_code=code,
                        item_name=name,
                        category=category,
                        quantity=qty,
                        unit=unit,
                        stock_status=stock_status,
                        updated_by=DEMO_ADMIN_ID,
                    )
                )

        existing_shifts = (
            (
                await session.execute(
                    select(PoskoShift.id).where(PoskoShift.posko_id == DEMO_POSKO_ID)
                )
            )
            .scalars()
            .all()
        )
        if not existing_shifts:
            session.add_all(
                [
                    PoskoShift(
                        posko_id=DEMO_POSKO_ID,
                        shift_name="Pagi (07:00 - 15:00 WIB)",
                        volunteer_name="Siti Rahmawati",
                        role_label="Koordinator Logistik",
                        starts_at=datetime(2026, 12, 8, 0, 0, tzinfo=UTC),
                        ends_at=datetime(2026, 12, 8, 8, 0, tzinfo=UTC),
                        notes="Pengecekan stok air bersih dan masker.",
                        updated_by=DEMO_ADMIN_ID,
                    ),
                    PoskoShift(
                        posko_id=DEMO_POSKO_ID,
                        shift_name="Sore (15:00 - 23:00 WIB)",
                        volunteer_name="Budi Santoso",
                        role_label="Operator Komunikasi HT",
                        starts_at=datetime(2026, 12, 8, 8, 0, tzinfo=UTC),
                        ends_at=datetime(2026, 12, 8, 16, 0, tzinfo=UTC),
                        notes="Pantau pengumuman resmi PVMBG dan BPBD Sleman.",
                        updated_by=DEMO_ADMIN_ID,
                    ),
                ]
            )

        await session.commit()
        print("Seed SIGAP-Posko (v2) selesai (idempoten).")


if __name__ == "__main__":
    asyncio.run(seed())
