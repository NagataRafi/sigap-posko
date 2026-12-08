"""Revisi kontrak API v2: checklist wajib approve, validator_scope, validator_requests,
dan point_reports.

Revision ID: 0002_contract_v2
Revises: 0001_initial_schema
Create Date: 2026-12-08
"""

from collections.abc import Sequence

import sqlalchemy as sa
from alembic import op
from sqlalchemy.dialects import postgresql

revision: str = "0002_contract_v2"
down_revision: str | Sequence[str] | None = "0001_initial_schema"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    validator_request_status_enum = postgresql.ENUM(
        "pending",
        "approved",
        "rejected",
        name="validator_request_status_enum",
        create_type=False,
    )
    point_report_type_enum = postgresql.ENUM(
        "sign_faded",
        "route_blocked",
        "capacity_changed",
        "other",
        name="point_report_type_enum",
        create_type=False,
    )
    point_report_status_enum = postgresql.ENUM(
        "open",
        "resolved",
        name="point_report_status_enum",
        create_type=False,
    )

    bind = op.get_bind()
    for enum_type in (
        validator_request_status_enum,
        point_report_type_enum,
        point_report_status_enum,
    ):
        enum_type.create(bind, checkfirst=True)

    # 1. Tambah kolom wilayah pada assembly_points untuk pencocokan validator_scope
    op.add_column("assembly_points", sa.Column("region_code", sa.String(length=32), nullable=True))
    op.add_column("assembly_points", sa.Column("region_name", sa.String(length=160), nullable=True))
    op.create_index("ix_assembly_points_region_code", "assembly_points", ["region_code"])

    # 2. Enforce checklist_snapshot wajib ada saat action = 'approve' di validation_logs
    op.create_check_constraint(
        "ck_validation_logs_approve_requires_checklist_snapshot",
        "validation_logs",
        "(action <> 'approve') OR "
        "(checklist_snapshot IS NOT NULL AND jsonb_typeof(checklist_snapshot) = 'object')",
    )

    # 3. Tabel validator_scope (cakupan wilayah per validator)
    op.create_table(
        "validator_scope",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "user_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("region_code", sa.String(length=32), nullable=False),
        sa.Column("region_name", sa.String(length=160), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.UniqueConstraint("user_id", "region_code", name="uq_validator_scope_user_region"),
    )
    op.create_index("ix_validator_scope_user_id", "validator_scope", ["user_id"])
    op.create_index("ix_validator_scope_region_code", "validator_scope", ["region_code"])

    # 4. Tabel validator_requests (pengajuan warga menjadi validator)
    op.create_table(
        "validator_requests",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "user_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("region_code", sa.String(length=32), nullable=False),
        sa.Column("region_name", sa.String(length=160), nullable=False),
        sa.Column("organization", sa.String(length=160), nullable=False),
        sa.Column("document_proof_url", sa.String(length=500), nullable=False),
        sa.Column("notes", sa.Text(), nullable=True),
        sa.Column(
            "status",
            validator_request_status_enum,
            nullable=False,
            server_default="pending",
        ),
        sa.Column(
            "reviewed_by",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("reviewed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("rejection_reason", sa.Text(), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
        sa.CheckConstraint(
            "(status <> 'rejected') OR "
            "(rejection_reason IS NOT NULL AND length(trim(rejection_reason)) > 0)",
            name="ck_validator_requests_reject_requires_reason",
        ),
    )
    op.create_index("ix_validator_requests_user_id", "validator_requests", ["user_id"])
    op.create_index("ix_validator_requests_region_code", "validator_requests", ["region_code"])
    op.create_index("ix_validator_requests_status", "validator_requests", ["status"])
    op.create_index("ix_validator_requests_created_at", "validator_requests", ["created_at"])

    # 5. Tabel point_reports (laporan kondisi titik kumpul oleh warga)
    op.create_table(
        "point_reports",
        sa.Column("id", postgresql.UUID(as_uuid=True), primary_key=True),
        sa.Column(
            "point_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("assembly_points.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "reporter_id",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("type", point_report_type_enum, nullable=False),
        sa.Column(
            "status",
            point_report_status_enum,
            nullable=False,
            server_default="open",
        ),
        sa.Column("note", sa.Text(), nullable=True),
        sa.Column("photo_url", sa.String(length=500), nullable=True),
        sa.Column(
            "resolved_by",
            postgresql.UUID(as_uuid=True),
            sa.ForeignKey("users.id", ondelete="SET NULL"),
            nullable=True,
        ),
        sa.Column("resolved_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            nullable=False,
            server_default=sa.func.now(),
        ),
    )
    op.create_index("ix_point_reports_point_id", "point_reports", ["point_id"])
    op.create_index("ix_point_reports_reporter_id", "point_reports", ["reporter_id"])
    op.create_index("ix_point_reports_status", "point_reports", ["status"])
    op.create_index("ix_point_reports_created_at", "point_reports", ["created_at"])


def downgrade() -> None:
    op.drop_index("ix_point_reports_created_at", table_name="point_reports")
    op.drop_index("ix_point_reports_status", table_name="point_reports")
    op.drop_index("ix_point_reports_reporter_id", table_name="point_reports")
    op.drop_index("ix_point_reports_point_id", table_name="point_reports")
    op.drop_table("point_reports")

    op.drop_index("ix_validator_requests_created_at", table_name="validator_requests")
    op.drop_index("ix_validator_requests_status", table_name="validator_requests")
    op.drop_index("ix_validator_requests_region_code", table_name="validator_requests")
    op.drop_index("ix_validator_requests_user_id", table_name="validator_requests")
    op.drop_table("validator_requests")

    op.drop_index("ix_validator_scope_region_code", table_name="validator_scope")
    op.drop_index("ix_validator_scope_user_id", table_name="validator_scope")
    op.drop_table("validator_scope")

    op.drop_constraint(
        "ck_validation_logs_approve_requires_checklist_snapshot",
        "validation_logs",
        type_="check",
    )

    op.drop_index("ix_assembly_points_region_code", table_name="assembly_points")
    op.drop_column("assembly_points", "region_name")
    op.drop_column("assembly_points", "region_code")

    bind = op.get_bind()
    for enum_name in (
        "point_report_status_enum",
        "point_report_type_enum",
        "validator_request_status_enum",
    ):
        postgresql.ENUM(name=enum_name).drop(bind, checkfirst=True)
