# Catatan Penggunaan AI (`AI_LOG.md`)

Dokumen ini mencatat pemakaian alat bantu AI secara transparan sesuai aturan kompetisi MAGMA API Hack 2026.

---

## Sesi 1 — 2026-12-08

- **Tanggal:** 2026-12-08 (WIB)
- **Alat:** Antigravity IDE (coding assistant agent)
- **Model:** Gemini 4 Neon
- **Peran & Lingkup Tugas:** Backend engineer — penyusunan kerangka awal backend (tanpa logika fitur inti, tanpa panggilan nyata ke MAGMA), kontrak OpenAPI contract-first, model SQLAlchemy 2.0 async + PostGIS + Alembic, layanan kerangka (`MagmaClient`, `TTLCache`, `MagmaRatePolicy`, validasi/encode ulang foto, loader checklist JSON), Docker Compose, CI GitHub Actions, pengujian unit/kontrak, dan dokumentasi komponen/arsitektur.
- **Batas yang Dipatuhi:**
  - Tidak membuat atau menyentuh `app/` (milik frontend).
  - Tidak mengubah `docs/design/`.
  - Tidak membuat `LICENSE` (menunggu keputusan manusia).
  - Tidak menyimpan kredensial nyata ataupun melakukan panggilan ke API MAGMA.
- **Berkas yang Dibuat:**
  - Akar repo: `.gitignore`, `.env.example`, `docker-compose.yml`, `README.md`
  - CI: `.github/workflows/server-ci.yml`
  - Dokumentasi: `docs/api/openapi.yaml`, `docs/COMPONENTS.md`, `docs/ARCHITECTURE.md`, `docs/AI_LOG.md`
  - Konfigurasi & kontainer server: `server/Dockerfile`, `server/pyproject.toml`, `server/requirements.txt`, `server/requirements-dev.txt`, `server/alembic.ini`
  - Kode inti server: `server/app/main.py`, `server/app/core/{config,errors,security}.py`, `server/app/db/{base,session}.py`
  - Model & migrasi: `server/app/models/{enums,user,assembly_point,point_photo,validation_log,posko,magma_sync_log}.py`, `server/migrations/{env.py,script.py.mako,versions/0001_initial_schema.py}`
  - Skema & router stub v1: `server/app/schemas/{common,auth,magma,point,route,checklist,validator,posko}.py`, `server/app/api/deps.py`, `server/app/api/v1/{router,health,auth,magma,points,route,checklists,validator,posko}.py`
  - Layanan & data statis: `server/app/services/{cache,rate_limiter,magma_client,image_upload,checklist_loader}.py`, `server/app/data/checklists.json`
  - Seed & pengujian: `server/scripts/seed.py`, `server/tests/{conftest,test_health,test_rate_limit,test_upload_validation,test_contract_stubs}.py`
- **Verifikasi:** Pemeriksaan lint (`ruff check` & `ruff format --check`), unit & contract test (`pytest`), dan audit keamanan dependensi (`pip-audit`).
