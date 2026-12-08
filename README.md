# SIGAP-Posko

Monorepo **SIGAP-Posko** — aplikasi kesiapsiagaan bencana geologi berbasis data resmi **MAGMA Indonesia (PVMBG)**.

> **Status Saat Ini:** Kerangka backend + kontrak API (`v0.1.0-skeleton`). Belum berisi logika fitur inti maupun panggilan nyata ke API MAGMA (`MAGMA_MODE=mock`; integrasi `RealMagmaClient` menunggu technical briefing 10 Des 2026).

---

## Struktur Monorepo

```text
sigap-posko/
├── app/                     # Aplikasi Flutter lintas platform (Android, iOS, Web)
├── server/                  # Backend FastAPI (Python 3.12) + SQLAlchemy 2.0 async + Alembic
│   ├── app/
│   │   ├── main.py
│   │   ├── core/            # config.py (pydantic-settings), security.py, errors.py
│   │   ├── db/              # base.py, session.py
│   │   ├── models/          # SQLAlchemy 2.0 + PostGIS geography(POINT, 4326)
│   │   ├── schemas/         # Pydantic v2 selaras dengan docs/api/openapi.yaml
│   │   ├── api/v1/          # Stub endpoint prefiks /api/v1
│   │   ├── services/        # cache.py, rate_limiter.py, magma_client.py, image_upload.py, checklist_loader.py
│   │   └── data/            # checklists.json (statis)
│   ├── migrations/          # Alembic async migrations (PostGIS)
│   ├── scripts/seed.py      # Seed data contoh idempoten
│   ├── tests/               # pytest (health, rate limit, upload validation, kontrak OpenAPI)
│   ├── Dockerfile
│   ├── pyproject.toml
│   ├── requirements.txt
│   └── requirements-dev.txt
├── docs/
│   ├── api/openapi.yaml     # Kontrak API OpenAPI 3.1.0 (contract-first)
│   ├── design/              # Aset & spesifikasi desain UI/UX
│   ├── ARCHITECTURE.md
│   ├── COMPONENTS.md
│   └── AI_LOG.md
├── .github/workflows/
│   └── server-ci.yml        # CI server: ruff + pytest + pip-audit
├── docker-compose.yml       # Layanan db (PostGIS) + server (FastAPI)
├── .env.example             # Templat variabel environment (tanpa nilai rahasia)
└── .gitignore
```

---

## Cara Menjalankan dengan Docker Compose

1. Salin templat environment (isi rahasia lokal saja; **jangan pernah commit `.env`**):
   ```bash
   cp .env.example .env
   ```
2. Jalankan database PostGIS dan server dalam satu perintah:
   ```bash
   docker compose up --build
   ```
3. Jalankan migrasi Alembic dan seed data contoh pada terminal terpisah:
   ```bash
   docker compose exec server alembic upgrade head
   docker compose exec server python -m scripts.seed
   ```
4. Verifikasi layanan:
   - Healthcheck: `http://localhost:8000/api/v1/health`
   - Swagger UI: `http://localhost:8000/docs`
   - Kontrak OpenAPI sumber kebenaran: [`docs/api/openapi.yaml`](docs/api/openapi.yaml)

---

## Pengembangan & Pengujian Lokal (Python 3.12)

```bash
cd server
python -m venv .venv
# Linux/macOS: source .venv/bin/activate | Windows PowerShell: .venv\Scripts\Activate.ps1
pip install -r requirements-dev.txt

ruff check .
ruff format --check .
pytest -v
pip-audit -r requirements.txt
```

Menjalankan server dev lokal:
```bash
uvicorn app.main:app --reload --port 8000
```

---

## Pengembangan & Pengujian Klien Flutter (`app/`)

Versi SDK terpin (disamakan antara lingkungan lokal dan CI `.github/workflows/app-ci.yml`):
- **Flutter:** `3.47.9` (`stable`)
- **Dart:** `3.13.7`
- **Material UI:** `material_ui` (`package:material_ui/material_ui.dart`)

```bash
cd app
flutter pub get
flutter analyze --fatal-infos
flutter test
flutter run -d chrome --dart-define=USE_MOCK=true
```

---

## Ringkasan Kontrak Endpoint (`/api/v1`)

Seluruh galat mengembalikan format seragam: `{"error": {"code": "...", "message": "..."}}`.

| Metode | Path | Keterangan |
| :--- | :--- | :--- |
| `GET` | `/api/v1/health` | Status kesehatan layanan & mode MAGMA aktif |
| `POST` | `/api/v1/auth/register` | Registrasi pengguna (`warga` \| `validator` \| `admin`) |
| `POST` | `/api/v1/auth/login` | Login akun demo/pengguna → JWT Bearer |
| `GET` | `/api/v1/auth/me` | Profil pengguna aktif (auth) |
| `GET` | `/api/v1/magma/status` | Daftar status MAGMA verbatim (`source`, `issued_at`, `fetched_at`, `freshness`) |
| `GET` | `/api/v1/points` | Daftar titik kumpul (`lat`, `lng`, `radius_km`, `status`) + kapasitas terpisah per status |
| `GET` | `/api/v1/points/{id}` | Detail satu titik kumpul |
| `POST` | `/api/v1/points` | Usulan titik baru (auth; status awal selalu `community`) |
| `POST` | `/api/v1/points/{id}/photos` | Unggah foto (auth; multipart, JPEG/PNG saja, batas ukuran, encode ulang) |
| `GET` | `/api/v1/route` | Proksi rute evakuasi (`foot` \| `car`) + cache TTL + atribusi OSM |
| `GET` | `/api/v1/checklists` | Daftar periksa kesiapsiagaan dari JSON statis |
| `GET` | `/api/v1/validator/queue` | Antrean usulan `community` (auth: `validator`/`admin`) |
| `POST` | `/api/v1/validator/points/{id}/approve` | Setujui usulan → `verified_volunteer` (auth: `validator`/`admin`) |
| `POST` | `/api/v1/validator/points/{id}/reject` | Tolak usulan dengan `reason` wajib (auth: `validator`/`admin`) |
| `GET` | `/api/v1/validator/audit` | Log audit verifikasi relawan (auth: `validator`/`admin`) |
| `GET` / `PUT` | `/api/v1/posko/{id}/logistics` | Lihat / perbarui stok logistik posko |
| `GET` / `PUT` | `/api/v1/posko/{id}/shifts` | Lihat / perbarui jadwal piket relawan posko |

---

## Aturan Git

- Kerangka awal berada pada branch `main`.
- Pengembangan fitur selanjutnya dilakukan melalui branch `feature/<nama>` dan Pull Request ke `main`.
- Pastikan `.env` tidak pernah ter-commit (`git status` sebelum push).
