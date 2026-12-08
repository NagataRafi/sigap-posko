"""Skema awal SIGAP-Posko dengan PostGIS geography(POINT, 4326).

Revision ID: 0001_initial_schema
Revises:
Create Date: 2026-12-08
"""

from collections.abc import Sequence

import geoalchemy2
import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "0001_initial_schema"
down_revision: str | Sequence[str] | None = None
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.execute("CREATE EXTENSION IF NOT EXISTS postgis")

    user_role_enum = postgresql.ENUM(
        "warga", "validator", "admin", name="user_role_enum", create_type=False
    )
    point_status_enum = postgresql.ENUM(
        "community",
        "verified_volunteer",
        "rejected",
        name="point_status_enum",
        create_type=False,
    )
    point_category_enum = postgresql.ENUM(
        "balai_desa",
        "lapangan",
        "sekolah",
        "masjid",
        "posko",
        "lainnya",
        name="point_category_enum",
        create_type=False,
    )
    validation_action_enum = postgresql.ENUM(
        "approve", "reject", name="validation_action_enum", create_type=False
    )
    stock_status_enum = postgresql.ENUM(
        "aman", "menipis", "habis", name="stock_status_enum", create_type=False
    )
    magma_freshness_enum = postgresql.ENUM(
        "fresh", "cache", "stale", name="magma_freshness_enum", create_type=False
    )
    magma_mode_enum = postgresql.ENUM("mock", "real", name="magma_mode_enum", create_type=False)

    bind = op.get_bind()
    for enum_type in (
        user_role_enum,
        point_status_enum,
        point_category_enum,
        validation_action_enum,
        stock_status_enum,
        magma_freshness_enum,
        magma_mode_enum,
    ):
        enum_type.create(bind, checkfirst=True)

    op.create_table(
        "users",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("email", sa.String(length=255), nullable=False),
        sa.Column("full_name", sa.String(length=120), nullable=False),
        sa.Column("password_hash", sa.String(length=255), nullable=False),
        sa.Column("role", user_role_enum, nullable=False, server_default="warga"),
        sa.Column("is_active", sa.Boolean(), nullable=False, server_default="true"),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.UniqueConstraint("email", name="uq_users_email"),
    )
    op.create_index("ix_users_email", "users", ["email"], unique=True)

    op.create_table(
        "assembly_points",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("name", sa.String(length=160), nullable=False),
        sa.Column("description", sa.Text(), nullable=True),
        sa.Column("status", point_status_enum, nullable=False, server_default="community"),
        sa.Column("category", point_category_enum, nullable=False, server_default="lainnya"),
        sa.Column("capacity", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("has_water", sa.Boolean(), nullable=False, server_default="false"),
        sa.Column("has_sanitation", sa.Boolean(), nullable=False, server_default="false"),
        sa.Column("is_disability_accessible", sa.Boolean(), nullable=False, server_default="false"),
        sa.Column("address", sa.String(length=300), nullable=True),
        sa.Column(
            "location",
            geoalchemy2.Geography(geometry_type="POINT", srid=4326, spatial_index=False),
            nullable=False,
        ),
        sa.Column(
            "created_by",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column(
            "verified_by",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("verified_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.CheckConstraint("capacity >= 0", name="ck_assembly_points_capacity_non_negative"),
        sa.CheckConstraint(
            "(status <> 'verified_volunteer') OR "
            "(verified_by IS NOT NULL AND verified_at IS NOT NULL)",
            name="ck_assembly_points_verified_requires_metadata",
        ),
    )
    op.create_index("ix_assembly_points_status", "assembly_points", ["status"])
    op.create_index("ix_assembly_points_status_capacity", "assembly_points", ["status", "capacity"])
    op.execute("CREATE INDEX ix_assembly_points_location ON assembly_points USING GIST (location)")

    op.execute(
        """
        CREATE VIEW v_assembly_point_capacity_by_status AS
        SELECT
            status,
            COUNT(*)::integer AS point_count,
            COALESCE(SUM(capacity), 0)::integer AS total_capacity
        FROM assembly_points
        GROUP BY status
        """
    )

    op.create_table(
        "point_photos",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "point_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("assembly_points.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "uploaded_by",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("storage_key", sa.String(length=255), nullable=False),
        sa.Column("content_type", sa.String(length=32), nullable=False),
        sa.Column("size_bytes", sa.Integer(), nullable=False),
        sa.Column("width", sa.Integer(), nullable=False),
        sa.Column("height", sa.Integer(), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.UniqueConstraint("storage_key", name="uq_point_photos_storage_key"),
        sa.CheckConstraint("size_bytes > 0", name="ck_point_photos_size_bytes_positive"),
        sa.CheckConstraint(
            "content_type IN ('image/jpeg', 'image/png')",
            name="ck_point_photos_allowed_mime_type",
        ),
    )
    op.create_index("ix_point_photos_point_id", "point_photos", ["point_id"])

    op.create_table(
        "validation_logs",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "point_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("assembly_points.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "validator_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("action", validation_action_enum, nullable=False),
        sa.Column("previous_status", point_status_enum, nullable=False),
        sa.Column("new_status", point_status_enum, nullable=False),
        sa.Column("reason", sa.Text(), nullable=True),
        sa.Column("checklist_snapshot", postgresql.JSONB(astext_type=sa.Text()), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.CheckConstraint(
            "(action <> 'reject') OR (reason IS NOT NULL AND length(trim(reason)) > 0)",
            name="ck_validation_logs_reject_requires_reason",
        ),
    )
    op.create_index("ix_validation_logs_point_id", "validation_logs", ["point_id"])
    op.create_index("ix_validation_logs_validator_id", "validation_logs", ["validator_id"])
    op.create_index("ix_validation_logs_created_at", "validation_logs", ["created_at"])

    op.create_table(
        "posko",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "assembly_point_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("assembly_points.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("name", sa.String(length=160), nullable=False),
        sa.Column("region", sa.String(length=160), nullable=False),
        sa.Column("contact_phone", sa.String(length=40), nullable=True),
        sa.Column("is_active", sa.Boolean(), nullable=False, server_default="true"),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.UniqueConstraint("assembly_point_id", name="uq_posko_assembly_point_id"),
    )

    op.create_table(
        "posko_logistics",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "posko_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("posko.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("item_code", sa.String(length=50), nullable=False),
        sa.Column("item_name", sa.String(length=120), nullable=False),
        sa.Column("category", sa.String(length=60), nullable=False, server_default="umum"),
        sa.Column("quantity", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("unit", sa.String(length=30), nullable=False),
        sa.Column("stock_status", stock_status_enum, nullable=False, server_default="aman"),
        sa.Column(
            "updated_by",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.CheckConstraint("quantity >= 0", name="ck_posko_logistics_quantity_non_negative"),
        sa.UniqueConstraint("posko_id", "item_code", name="uq_posko_logistics_posko_item_code"),
    )
    op.create_index("ix_posko_logistics_posko_id", "posko_logistics", ["posko_id"])

    op.create_table(
        "posko_shifts",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "posko_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("posko.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("shift_name", sa.String(length=80), nullable=False),
        sa.Column("volunteer_name", sa.String(length=120), nullable=False),
        sa.Column("role_label", sa.String(length=80), nullable=False),
        sa.Column("contact_phone", sa.String(length=40), nullable=True),
        sa.Column("starts_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("ends_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("notes", sa.Text(), nullable=True),
        sa.Column(
            "updated_by",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.CheckConstraint("ends_at > starts_at", name="ck_posko_shifts_shift_time_order"),
    )
    op.create_index("ix_posko_shifts_posko_id", "posko_shifts", ["posko_id"])

    op.create_table(
        "magma_sync_log",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column("mode", magma_mode_enum, nullable=False, server_default="mock"),
        sa.Column("endpoint", sa.String(length=200), nullable=False),
        sa.Column("status_code", sa.Integer(), nullable=False),
        sa.Column("freshness", magma_freshness_enum, nullable=False),
        sa.Column("item_count", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("error_message", sa.Text(), nullable=True),
        sa.Column(
            "synced_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
    )
    op.create_index("ix_magma_sync_log_synced_at", "magma_sync_log", ["synced_at"])


def downgrade() -> None:
    op.drop_index("ix_magma_sync_log_synced_at", table_name="magma_sync_log")
    op.drop_table("magma_sync_log")
    op.drop_index("ix_posko_shifts_posko_id", table_name="posko_shifts")
    op.drop_table("posko_shifts")
    op.drop_index("ix_posko_logistics_posko_id", table_name="posko_logistics")
    op.drop_table("posko_logistics")
    op.drop_table("posko")
    op.drop_index("ix_validation_logs_created_at", table_name="validation_logs")
    op.drop_index("ix_validation_logs_validator_id", table_name="validation_logs")
    op.drop_index("ix_validation_logs_point_id", table_name="validation_logs")
    op.drop_table("validation_logs")
    op.drop_index("ix_point_photos_point_id", table_name="point_photos")
    op.drop_table("point_photos")
    op.execute("DROP VIEW IF EXISTS v_assembly_point_capacity_by_status")
    op.execute("DROP INDEX IF EXISTS ix_assembly_points_location")
    op.drop_index("ix_assembly_points_status_capacity", table_name="assembly_points")
    op.drop_index("ix_assembly_points_status", table_name="assembly_points")
    op.drop_table("assembly_points")
    op.drop_index("ix_users_email", table_name="users")
    op.drop_table("users")

    bind = op.get_bind()
    for enum_name in (
        "magma_mode_enum",
        "magma_freshness_enum",
        "stock_status_enum",
        "validation_action_enum",
        "point_category_enum",
        "point_status_enum",
        "user_role_enum",
    ):
        postgresql.ENUM(name=enum_name).drop(bind, checkfirst=True)
