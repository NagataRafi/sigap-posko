# Arsitektur Backend — SIGAP-Posko

## 1. Gambaran Umum

SIGAP-Posko adalah aplikasi kesiapsiagaan bencana geologi berbasis data resmi **MAGMA Indonesia (PVMBG)**. Backend dibangun menggunakan **FastAPI (Python 3.12)** dengan **PostgreSQL + PostGIS** di dalam **Docker Compose**, dirancang berjalan pada laptop/server lokal dan terekspos ke klien Flutter (Android/iOS/Web) melalui **tunnel HTTPS**.

```mermaid
flowchart LR
    Client["Klien Flutter (Android / iOS / Web)"] -->|HTTPS via Tunnel| API["FastAPI Server (/api/v1)"]
    API --> EndpointRL["EndpointRateLimitPolicy\n(Login, Register, Upload, Report per IP/Akun)"]
    API --> Cache["TTLCache + MagmaRatePolicy\n(Login <= 1x/jam, Poll >= 3 dtk)"]
    Cache -->|"MAGMA_MODE=mock (default)"| Mock["MockMagmaClient (Data Contoh)"]
    Cache -->|"MAGMA_MODE=real"| Real["RealMagmaClient (/api/login/stakeholder + /api/v2/volcano/var)"]
    Cache -->|"MAGMA_MODE=snapshot (fallback demo)"| Snap["SnapshotMagmaClient (data/magma_snapshot.json)"]
    API -->|SQLAlchemy 2.0 Async + asyncpg| DB["PostgreSQL 16 + PostGIS 3.4\n(Layanan Terpisah)"]
    API -->|HTTP Proxy + Cache TTL| Routing["OSRM / ORS\n(© OpenStreetMap contributors)"]
    API -->|Baca Statis| JSON["checklists.json"]
```

---

## 2. Prinsip Kepatuhan & Batas Keamanan

1. **Kredensial MAGMA Khusus Server:** `MAGMA_APP_ID` dan `MAGMA_SECRET_KEY` disimpan sebagai `SecretStr` di environment server (`.env`), tidak pernah dikirim ke klien Flutter, tidak muncul di respons API, dan `.env` diblokir oleh `.gitignore`.
2. **Pembatasan Frekuensi Terpisah (Upstream MAGMA vs Endpoint Klien):**
   - `TTLCache` (`server/app/services/cache.py`) menyediakan penyimpanan TTL dengan transisi eksplisit `fresh` → `cache` → `stale` untuk ketahanan saat upstream melambat/offline.
   - `MagmaRatePolicy` (`server/app/services/rate_limiter.py`) menegakkan dua aturan keras kompetisi:
     - **Login MAGMA maksimal 1x/jam (3600 detik)** dengan caching bearer token di memori + persisten di disk server (`MagmaTokenStore`, `data/magma_token.json`, diabaikan oleh `.gitignore`).
     - **Polling data upstream minimal berjarak 3,0 detik**.
     - **Fallback Snapshot (`MAGMA_MODE=snapshot`):** Admin dapat memanggil endpoint tersembunyi `POST /api/v1/admin/magma/snapshot` (`include_in_schema=False`) untuk mengambil data asli sekali melalui `RealMagmaClient` lalu menyimpannya beserta `fetched_at` asli (`MagmaSnapshotStore`, `data/magma_snapshot.json`); saat melewati `MAGMA_STALE_MAX_AGE_SECONDS`, `freshness` otomatis diturunkan menjadi `stale`.
   - `EndpointRateLimitPolicy` (`server/app/services/endpoint_rate_limiter.py`) adalah kelas jendela geser terpisah untuk melindungi endpoint klien (`POST /auth/login`, `POST /auth/register`, `POST /points/{id}/photos`, `POST /points/{id}/reports`) per IP dan/atau akun, mengembalikan HTTP `429` dengan format galat seragam.
   - Seluruh limiter menerima fungsi `clock` yang dapat disuntikkan sehingga teruji secara deterministik lewat unit test jam palsu.
3. **Kejujuran Data MAGMA (Verbatim):**
   - Teks status/tingkat aktivitas dari MAGMA diteruskan **apa adanya** pada kolom `raw_text` tanpa skala risiko buatan sendiri atau tafsir tambahan.
   - Setiap item wajib memuat `source: "MAGMA Indonesia, PVMBG"`, `issued_at`, `fetched_at`, dan `freshness` (`fresh` | `cache` | `stale`).
   - Pada mode `mock`, setiap item diberi penanda eksplisit `is_sample: true` dan `sample_label`.
4. **Pemisahan Status Titik Kumpul & Checklist Verifikasi Wajib (Kontrak v2):**
   - Setiap usulan titik baru selalu memiliki status default `community` (usulan komunitas menunggu verifikasi).
   - Verifikasi relawan (`POST /api/v1/validator/points/{id}/approve`) **wajib** menyertakan objek `checklist` lengkap 6 butir boolean (`capacity_ok`, `water_ok`, `toilet_ok`, `disability_access_ok`, `fire_protection_ok`, `hazard_distance_ok`); tanpa checklist lengkap mengembalikan HTTP `422`. Seluruh butir disimpan ke `validation_logs.checklist_snapshot`.
   - Status hasil persetujuan adalah `verified_volunteer` (bukan status resmi pemerintah).
   - Ringkasan kapasitas di API (`summary_by_status`) serta view database (`v_assembly_point_capacity_by_status`) memisahkan tegas kapasitas `community` dan `verified_volunteer`.
5. **Pengelolaan Peran & Cakupan Wilayah Validator (Kontrak v2):**
   - `POST /api/v1/auth/register` publik **hanya** menghasilkan peran `warga` (pengiriman field peran tambahan ditolak dengan `422`).
   - Akun `admin` dibuat secara eksklusif lewat skrip seed / variabel environment (`SEED_ADMIN_EMAIL`, `SEED_ADMIN_PASSWORD`), bukan lewat API publik.
   - Warga yang ingin menjadi relawan validator mengajukan lewat `POST /api/v1/auth/validator-requests` dengan bukti dokumen; admin meninjau melalui `GET /api/v1/admin/validator-requests` serta `POST /api/v1/admin/validator-requests/{id}/approve|reject`.
   - Kewenangan validator dibatasi pada wilayah di tabel `validator_scope` (`user_id`, `region_code`, `region_name`). Akses/keputusan titik di luar wilayah mengembalikan HTTP `403` (`OUT_OF_REGION_SCOPE`); `admin` bebas lintas wilayah.
6. **Laporan Kondisi Titik (`point_reports`):**
   - Warga terautentikasi melaporkan kondisi titik (`sign_faded`, `route_blocked`, `capacity_changed`, `other`) lewat `POST /api/v1/points/{id}/reports` dengan status awal `open` (status: `open` | `resolved`).
   - Validator melihat laporan sesuai cakupan wilayahnya melalui `GET /api/v1/validator/reports`.
7. **Keamanan Unggahan Foto:**
   - Endpoint `POST /api/v1/points/{id}/photos` membatasi laju per IP/akun, membatasi ukuran (`UPLOAD_MAX_BYTES`), memverifikasi isi biner (hanya `JPEG` dan `PNG`), mengecilkan dimensi bila berlebih, lalu melakukan **encode ulang** dengan Pillow untuk membuang metadata EXIF/GPS dan potensi muatan polyglot.
8. **Format Galat Seragam & CORS:**
   - Seluruh galat (domain, HTTP, validasi 422, rate limit 429, maupun 500) dikembalikan dalam bentuk `{"error": {"code": "...", "message": "..."}}`.
   - CORS dikonfigurasi eksplisit melalui variabel environment `CORS_ORIGINS`.

---

## 3. Model Data (PostgreSQL + PostGIS)

Migrasi Alembic (`0001_initial_schema.py` + `0002_contract_v2.py`) mengaktifkan ekstensi `postgis` dan membentuk 11 tabel utama + 1 view:

| Tabel / View | Peran Utama |
| :--- | :--- |
| `users` | Akun pengguna (`warga`, `validator`, `admin`) dengan hash kata sandi Argon2id |
| `validator_scope` *(v2)* | Cakupan wilayah kewenangan validator (`user_id`, `region_code`, `region_name`, unik per pasangan user & region) |
| `validator_requests` *(v2)* | Pengajuan warga menjadi validator beserta bukti dokumen & status tinjauan admin (`pending`, `approved`, `rejected`) |
| `assembly_points` | Titik kumpul dengan kolom PostGIS `geography(POINT, 4326)` berindeks GiST, status default `community`, kolom wilayah `region_code`/`region_name` *(v2)*, fasilitas (`has_water`, `has_sanitation`, `is_disability_accessible`), serta indeks `(status, capacity)` |
| `v_assembly_point_capacity_by_status` | View agregasi jumlah titik & total kapasitas terpisah per status |
| `point_photos` | Metadata foto tervalidasi (hanya `image/jpeg` dan `image/png`) |
| `point_reports` *(v2)* | Laporan kondisi titik oleh warga (`sign_faded`, `route_blocked`, `capacity_changed`, `other`; status `open` \| `resolved`) |
| `validation_logs` | Jejak audit persetujuan/penolakan validator (`reject` wajib `reason`; `approve` wajib `checklist_snapshot` objek 6 butir *(v2)*) |
| `posko` | Entitas posko kesiapsiagaan (dapat tertaut ke `assembly_points`) |
| `posko_logistics` | Daftar stok logistik posko per `item_code` |
| `posko_shifts` | Jadwal piket relawan posko (`ends_at > starts_at`) |
| `magma_sync_log` | Riwayat sinkronisasi data MAGMA (`mode`, `freshness`, `status_code`, `item_count`) |

---

## 4. Rencana Pasca Technical Briefing (10 Des 2026)

- Melengkapi `RealMagmaClient` sesuai spesifikasi resmi endpoint, payload autentikasi `App ID`/`Secret Key`, dan format respons MAGMA Indonesia (PVMBG).
- Menghubungkan router stub (`auth`, `admin`, `points`, `validator`, `posko`, `route`) ke sesi PostgreSQL+PostGIS serta integrasi klien HTTP OSRM/ORS pada branch `feature/<nama>` masing-masing.
