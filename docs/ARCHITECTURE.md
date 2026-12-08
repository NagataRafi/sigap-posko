# Arsitektur Backend — SIGAP-Posko

## 1. Gambaran Umum

SIGAP-Posko adalah aplikasi kesiapsiagaan bencana geologi berbasis data resmi **MAGMA Indonesia (PVMBG)**. Backend dibangun menggunakan **FastAPI (Python 3.12)** dengan **PostgreSQL + PostGIS** di dalam **Docker Compose**, dirancang berjalan pada laptop/server lokal dan terekspos ke klien Flutter (Android/iOS/Web) melalui **tunnel HTTPS**.

```mermaid
flowchart LR
    Client["Klien Flutter (Android / iOS / Web)"] -->|HTTPS via Tunnel| API["FastAPI Server (/api/v1)"]
    API --> Cache["TTLCache + MagmaRatePolicy\n(Login <= 1x/jam, Poll >= 3 dtk)"]
    Cache -->|"MAGMA_MODE=mock (saat ini)"| Mock["MockMagmaClient (Data Contoh)"]
    Cache -->|"MAGMA_MODE=real (pasca 10 Des)"| Real["RealMagmaClient (MAGMA PVMBG API)"]
    API -->|SQLAlchemy 2.0 Async + asyncpg| DB["PostgreSQL 16 + PostGIS 3.4\n(Layanan Terpisah)"]
    API -->|HTTP Proxy + Cache TTL| Routing["OSRM / ORS\n(© OpenStreetMap contributors)"]
    API -->|Baca Statis| JSON["checklists.json"]
```

---

## 2. Prinsip Kepatuhan & Batas Keamanan

1. **Kredensial MAGMA Khusus Server:** `MAGMA_APP_ID` dan `MAGMA_SECRET_KEY` disimpan sebagai `SecretStr` di environment server (`.env`), tidak pernah dikirim ke klien Flutter, tidak muncul di respons API, dan `.env` diblokir oleh `.gitignore`.
2. **Pembatasan Frekuensi & Cache Terpisah:**
   - `TTLCache` (`server/app/services/cache.py`) menyediakan penyimpanan TTL dengan transisi eksplisit `fresh` → `cache` → `stale` untuk ketahanan saat upstream melambat/offline.
   - `MagmaRatePolicy` (`server/app/services/rate_limiter.py`) menegakkan dua aturan keras:
     - **Login MAGMA maksimal 1x/jam (3600 detik)** dengan caching bearer token di server.
     - **Polling data upstream minimal berjarak 3,0 detik**.
   - Keduanya menerima fungsi `clock` yang dapat disuntikkan sehingga aturan waktu teruji secara deterministik lewat unit test jam palsu.
3. **Kejujuran Data MAGMA (Verbatim):**
   - Teks status/tingkat aktivitas dari MAGMA diteruskan **apa adanya** pada kolom `raw_text` tanpa skala risiko buatan sendiri atau tafsir tambahan.
   - Setiap item wajib memuat `source: "MAGMA Indonesia, PVMBG"`, `issued_at`, `fetched_at`, dan `freshness` (`fresh` | `cache` | `stale`).
   - Pada mode `mock`, setiap item diberi penanda eksplisit `is_sample: true` dan `sample_label`.
4. **Pemisahan Status Titik Kumpul:**
   - Setiap usulan titik baru selalu memiliki status default `community` (usulan komunitas menunggu verifikasi).
   - Verifikasi relawan mengubah status menjadi `verified_volunteer` (bukan status resmi pemerintah) dan dicatat pada `validation_logs`.
   - Ringkasan kapasitas di API (`summary_by_status`) serta view database (`v_assembly_point_capacity_by_status`) memisahkan tegas kapasitas `community` dan `verified_volunteer`.
5. **Keamanan Unggahan Foto:**
   - Endpoint `POST /api/v1/points/{id}/photos` membatasi ukuran (`UPLOAD_MAX_BYTES`), memverifikasi isi biner (hanya `JPEG` dan `PNG`, tidak mempercayai header MIME klien), mengecilkan dimensi bila berlebih, lalu melakukan **encode ulang** dengan Pillow untuk membuang metadata EXIF/GPS dan potensi muatan polyglot.
6. **Format Galat Seragam & CORS:**
   - Seluruh galat (domain, HTTP, validasi 422, maupun 500) dikembalikan dalam bentuk `{"error": {"code": "...", "message": "..."}}`.
   - CORS dikonfigurasi eksplisit melalui variabel environment `CORS_ORIGINS`.

---

## 3. Model Data (PostgreSQL + PostGIS)

Migrasi awal (`server/migrations/versions/0001_initial_schema.py`) mengaktifkan ekstensi `postgis` dan membentuk 8 tabel utama + 1 view:

| Tabel / View | Peran Utama |
| :--- | :--- |
| `users` | Akun pengguna (`warga`, `validator`, `admin`) dengan hash kata sandi Argon2id |
| `assembly_points` | Titik kumpul dengan kolom PostGIS `geography(POINT, 4326)` berindeks GiST, status default `community`, fasilitas (`has_water`, `has_sanitation`, `is_disability_accessible`), serta indeks `(status, capacity)` |
| `v_assembly_point_capacity_by_status` | View agregasi jumlah titik & total kapasitas terpisah per status |
| `point_photos` | Metadata foto tervalidasi (hanya `image/jpeg` dan `image/png`) |
| `validation_logs` | Jejak audit persetujuan/penolakan validator (`reject` wajib memiliki `reason`) |
| `posko` | Entitas posko kesiapsiagaan (dapat tertaut ke `assembly_points`) |
| `posko_logistics` | Daftar stok logistik posko per `item_code` |
| `posko_shifts` | Jadwal piket relawan posko (`ends_at > starts_at`) |
| `magma_sync_log` | Riwayat sinkronisasi data MAGMA (`mode`, `freshness`, `status_code`, `item_count`) |

---

## 4. Rencana Pasca Technical Briefing (10 Des 2026)

- Melengkapi `RealMagmaClient` sesuai spesifikasi resmi endpoint, payload autentikasi `App ID`/`Secret Key`, dan format respons MAGMA Indonesia (PVMBG).
- Menghubungkan router stub (`auth`, `points`, `validator`, `posko`, `route`) ke sesi PostgreSQL+PostGIS serta integrasi klien HTTP OSRM/ORS pada branch `feature/<nama>` masing-masing.
