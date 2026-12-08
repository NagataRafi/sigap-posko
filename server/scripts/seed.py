"""Skrip seed idempoten untuk data contoh awal SIGAP-Posko.

Mengisi:
- Akun demo untuk setiap peran: warga, validator, admin (hanya untuk pengembangan lokal)
- Titik kumpul terverifikasi relawan: Balai Desa Pakembinangun
- Titik kumpul usulan komunitas: Lapangan SMPN 2 Pakem
- Riwayat audit awal + Posko Siaga Pakembinangun (logistik & jadwal piket)

Jalankan dari direktori `server/`:
    python -m scripts.seed
"""

import asyncio
import uuid
from datetime import UTC, datetime

from app.core.security import hash_password
from app.db.session import AsyncSessionLocal
from app.models.assembly_point import AssemblyPoint
from app.models.enums import (
    PointCategory,
    PointStatus,
    StockStatus,
    UserRole,
    ValidationAction,
)
from app.models.posko import Posko, PoskoLogistic, PoskoShift
from app.models.user import User
from app.models.validation_log import ValidationLog
from geoalchemy2.elements import WKTElement
from sqlalchemy import select

DEMO_WARGA_ID = uuid.UUID("11111111-1111-4111-8111-111111111101")
DEMO_VALIDATOR_ID = uuid.UUID("11111111-1111-4111-8111-111111111102")
DEMO_ADMIN_ID = uuid.UUID("11111111-1111-4111-8111-111111111103")

BALAI_DESA_ID = uuid.UUID("22222222-2222-4222-8222-222222222201")
LAPANGAN_SMPN2_ID = uuid.UUID("22222222-2222-4222-8222-222222222202")
AUDIT_LOG_ID = uuid.UUID("33333333-3333-4333-8333-333333333301")
DEMO_POSKO_ID = uuid.UUID("44444444-4444-4444-8444-444444444401")

DEMO_PASSWORD = "DemoPassword123!"


async def seed() -> None:
    """Memasukkan data contoh awal secara idempoten."""
    seeded_at = datetime(2026, 12, 8, 8, 0, tzinfo=UTC)

    async with AsyncSessionLocal() as session:
        demo_users = [
            (DEMO_WARGA_ID, "warga@sigap-posko.local", "Warga Pakem (Demo)", UserRole.WARGA),
            (
                DEMO_VALIDATOR_ID,
                "validator@sigap-posko.local",
                "Relawan Validator Sleman (Demo)",
                UserRole.VALIDATOR,
            ),
            (DEMO_ADMIN_ID, "admin@sigap-posko.local", "Admin Posko (Demo)", UserRole.ADMIN),
        ]
        for uid, email, full_name, role in demo_users:
            existing = await session.get(User, uid)
            if existing is None:
                session.add(
                    User(
                        id=uid,
                        email=email,
                        full_name=full_name,
                        password_hash=hash_password(DEMO_PASSWORD),
                        role=role,
                        is_active=True,
                    )
                )

        await session.flush()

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
                    location=WKTElement("POINT(110.4175 -7.6695)", srid=4326),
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
                    reason="Verifikasi fisik lapangan selesai: lokasi aman, air bersih & MCK ada.",
                    checklist_snapshot={
                        "lokasi_aman": True,
                        "akses_kendaraan": True,
                        "air_dan_mck": True,
                        "kapasitas_sesuai": True,
                    },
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
        print("Seed SIGAP-Posko selesai (idempoten).")


if __name__ == "__main__":
    asyncio.run(seed())
