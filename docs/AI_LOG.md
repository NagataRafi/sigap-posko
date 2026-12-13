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

---

## Sesi 2 — 2026-12-08

- **Tanggal:** 2026-12-08 (WIB)
- **Alat:** Antigravity IDE (coding assistant agent)
- **Model:** Gemini 4 Neon
- **Peran & Lingkup Tugas:** Flutter engineer — penyusunan kerangka awal aplikasi lintas platform (`app/`, `sigap_posko`, target `android`, `ios`, `web`) tanpa logika fitur inti: struktur feature-first (`lib/core` + `lib/features`), tema Material 3 & token status titik kumpul dari `docs/design/tokens.json` dengan font lokal `Inter` (SIL OFL 1.1), routing `go_router` (layar `01`–`13` + layar Web + Bottom Nav 4 item), lapisan data repositori Mock & Remote (`dio` stub) via `--dart-define=USE_MOCK` & `API_BASE_URL`, penyimpanan token lewat `flutter_secure_storage`, cache luring sederhana lewat `shared_preferences`, widget kepatuhan bersama (`lib/core/compliance`), pengujian widget & unit, CI GitHub Actions (`app-ci.yml`), serta pembaruan `docs/COMPONENTS.md` dan `docs/AI_LOG.md`.
- **Batas yang Dipatuhi:**
  - Tidak mengubah `server/`, `docs/api/`, maupun `docs/design/`.
  - Tidak menggunakan Google Maps maupun Firebase.
  - Tidak menyimpan kredensial atau rahasia apa pun di sisi klien.
- **Berkas yang Dibuat / Diperbarui:**
  - Aplikasi Flutter: `app/` (`pubspec.yaml`, `assets/fonts/inter/*`, `lib/main.dart`, `lib/app.dart`, `lib/core/{config,theme,compliance,network,routing}/*`, `lib/features/{magma_status,map,points,checklist,auth,validator,posko,about}/*`, `test/{beranda_widget_test,skeleton_unit_test}.dart`)
  - CI: `.github/workflows/app-ci.yml`
  - Dokumentasi: `docs/COMPONENTS.md`, `docs/AI_LOG.md`
- **Verifikasi:** `flutter analyze --fatal-infos` (0 issues), `flutter test` (5/5 lulus — 1 widget test Beranda mock + 4 unit test), dan uji jalan pada Chrome (`flutter run -d chrome --dart-define=USE_MOCK=true`). Emulator Android belum tersedia di mesin lokal (tidak ada AVD/system image lengkap dan ruang disk drive `C:` terbatas untuk mengunduh image emulator & cache Gradle).

---

## Sesi 3 — 2026-12-08

- **Tanggal:** 2026-12-08 (WIB)
- **Alat:** Antigravity IDE (coding assistant agent)
- **Model:** Gemini 4 Neon
- **Peran & Lingkup Tugas:** Flutter engineer — perbaikan kegagalan CI `App CI / analyze-and-test` pada branch `feature/app-skeleton` (21 info `deprecated_member_use` akibat impor `package:flutter/material.dart` pada Flutter 3.50 di runner CI). Menambahkan dependensi langsung `material_ui` (`1.13.0`, lisensi BSD-3-Clause diverifikasi langsung dari pub.dev), menjalankan migrasi resmi `dart fix --apply --code=migrate_design_widgets` pada 21 berkas, mengaudit kompatibilitas `material_ui` pada seluruh paket langsung (mengidentifikasi `flutter_map 8.4.0` masih mengimpor `flutter/material.dart` hanya pada widget atribusi bawaan), menyamakan & mem-pin versi Flutter `3.47.9` (Dart `3.13.7`) di `.github/workflows/app-ci.yml` dan `README.md`/`app/README.md`, serta memperbarui `docs/COMPONENTS.md` dan `docs/AI_LOG.md`.
- **Batas yang Dipatuhi:**
  - Tidak mengubah `server/` maupun `docs/design/`.
  - Tidak menurunkan aturan lint (`--fatal-infos` tetap dipertahankan).
- **Berkas yang Diubah:**
  - `app/pubspec.yaml`, `app/pubspec.lock`, `app/README.md`, 21 berkas Dart di `app/lib/**` dan `app/test/beranda_widget_test.dart`
  - `.github/workflows/app-ci.yml`, `README.md`, `docs/COMPONENTS.md`, `docs/AI_LOG.md`
- **Verifikasi:** `flutter analyze --fatal-infos`, `flutter test`, uji jalan `flutter run -d chrome --dart-define=USE_MOCK=true` (termasuk navigasi bottom nav & routing), dan verifikasi status CI GitHub Actions pasca push.

---

## Sesi 4 — 2026-12-08

- **Tanggal:** 2026-12-08 (WIB)
- **Alat:** Antigravity IDE (coding assistant agent)
- **Model:** Gemini 4 Neon
- **Peran & Lingkup Tugas:** Backend engineer — revisi kontrak API v2 (`0.2.0-skeleton`, branch `feature/contract-v2` di `D:\sigap-posko`) tanpa logika fitur inti:
  1. Mewajibkan body `checklist` 6 butir boolean pada `POST /api/v1/validator/points/{id}/approve` (tanpa checklist lengkap → `422`) dan menyimpan seluruhnya pada `validation_logs`.
  2. Menambahkan model & tabel `validator_scope` (`user_id`, `region_code`, `region_name`) serta `region_code`/`region_name` pada `assembly_points`; menegakkan filter antrean/laporan & HTTP `403` (`OUT_OF_REGION_SCOPE`) untuk validator di luar wilayahnya (admin bebas).
  3. Membatasi `POST /api/v1/auth/register` publik hanya untuk peran `warga`, menambahkan `POST /api/v1/auth/validator-requests` (auth warga), serta endpoint admin (`GET /api/v1/admin/validator-requests`, `POST /api/v1/admin/validator-requests/{id}/approve|reject`); akun admin hanya dari seed/env.
  4. Menambahkan laporan kondisi titik (`POST /api/v1/points/{id}/reports` dan `GET /api/v1/validator/reports`, status `open|resolved`).
  5. Menambahkan kelas pembatas laju terpisah `EndpointRateLimitPolicy` (`server/app/services/endpoint_rate_limiter.py`) per IP/akun untuk `login`, `register`, `upload_photo`, dan `report` beserta pengujian deterministik.
  6. Menambahkan migrasi Alembic `0002_contract_v2.py`, memperbarui `seed.py`, `docs/api/openapi.yaml`, `docs/ARCHITECTURE.md`, dan pengujian kesesuaian OpenAPI dengan rute FastAPI.
- **Batas yang Dipatuhi:**
  - Tidak mengubah `app/` maupun `docs/design/`.
  - Tidak mengubah format galat seragam `{"error": {"code": "...", "message": "..."}}` maupun label sumber `"MAGMA Indonesia, PVMBG"`.
- **Berkas yang Dibuat / Diperbarui:**
  - Kontrak & dokumentasi: `docs/api/openapi.yaml`, `docs/ARCHITECTURE.md`, `docs/AI_LOG.md`
  - Model & migrasi: `server/app/models/{enums,assembly_point,validation_log,validator_scope,validator_request,point_report,__init__}.py`, `server/migrations/versions/0002_contract_v2.py`
  - Layanan, skema, & router stub: `server/app/core/config.py`, `server/app/services/endpoint_rate_limiter.py`, `server/app/schemas/{auth,point,validator}.py`, `server/app/api/deps.py`, `server/app/api/v1/{router,auth,admin,points,validator}.py`
  - Seed & pengujian: `server/scripts/seed.py`, `server/tests/{conftest,test_contract_stubs,test_rate_limit}.py`
- **Verifikasi:** `ruff check .`, `ruff format --check .`, `pytest -v`, dan `pip-audit -r requirements.txt`.

---

## Sesi 5 — 2026-12-10

- **Tanggal:** 2026-12-10 (WIB)
- **Alat:** Antigravity IDE (coding assistant agent)
- **Model:** Gemini 4 Hydrogen
- **Peran & Lingkup Tugas:** Release / DevOps engineer — penyusunan pipeline rilis & keamanan klien Flutter (`chore/release-pipeline`, tanpa menyentuh `server/` dan `docs/design/` serta tanpa menambah fitur inti):
  1. Menyiapkan workflow rilis Android APK bertanda tangan saat tag `v*` (`.github/workflows/release-android.yml`) dengan keystore dari GitHub Secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`), konfigurasi `signingConfig` di `app/android/app/build.gradle.kts`, serta panduan pembuatan & pencadangan keystore di `docs/RELEASE.md`.
  2. Menyiapkan workflow build & deploy Web (`.github/workflows/deploy-web.yml`) dengan `--base-href` dinamis (`/` untuk Cloudflare Pages, `/sigap-posko/` untuk GitHub Pages) serta `app/web/_redirects` untuk SPA routing. Mengecek status repo `NagataRafi/sigap-posko` (`PRIVATE`, GitHub Pages `404`), sehingga menyiapkan Cloudflare Pages sebagai jalur utama untuk repo private.
  3. Menyiapkan workflow manual iOS (`workflow_dispatch`, runner `macos-latest`) untuk IPA tanpa tanda tangan (`.github/workflows/build-ios-unsigned.yml`) dan mendokumentasikan batasan sideload (AltStore/Sideloadly, masa berlaku 7 hari) serta kuota menit macOS di repo private.
  4. Menambahkan job `osv-scan` (`google/osv-scanner-action/osv-scanner-action@v2.7.1`) untuk `app/pubspec.lock` dengan unggahan artefak `osv-pubspec-lock-report` pada `.github/workflows/app-ci.yml`.
  5. Memastikan `flutter analyze --fatal-infos` dan `flutter test` tetap hijau pada Flutter `3.47.9`, serta memperbarui `docs/COMPONENTS.md` dan `docs/AI_LOG.md`.
- **Batas yang Dipatuhi:**
  - Tidak mengubah `server/` maupun `docs/design/`.
  - Tidak menyimpan berkas keystore maupun kata sandi di repository.
  - Tidak memicu workflow macOS iOS secara otomatis.
- **Berkas yang Dibuat / Diperbarui:**
  - Workflow CI/CD: `.github/workflows/{app-ci,release-android,deploy-web,build-ios-unsigned}.yml`
  - Konfigurasi rilis klien: `app/android/app/build.gradle.kts`, `app/web/_redirects`
  - Dokumentasi: `docs/RELEASE.md`, `docs/COMPONENTS.md`, `docs/AI_LOG.md`
- **Verifikasi:** `flutter --version` (`3.47.9` / Dart `3.13.7`), `flutter analyze --fatal-infos`, `flutter test`, `flutter build web --release --base-href /`, dan pemeriksaan CI GitHub Actions pasca push.

---

## Sesi 6 — 2026-12-10 (Fase 1: Sinkron Kontrak v2 + Beranda + Auth)

- **Tanggal:** 2026-12-10 (WIB)
- **Alat:** Antigravity IDE (coding assistant agent)
- **Model:** Gemini 4 Hydrogen
- **Peran & Lingkup Tugas:** Flutter engineer — implementasi **Fase 1** pada branch `feature/fase-1-home-auth` (`app/` saja):
  1. Penyesuaian lapisan remote & domain ke kontrak API v2: `register` publik tanpa parameter `role`, pengajuan peran validator (`POST /auth/validator-requests`), parsing `scopes` pada `UserProfile`, `region_code`/`region_name` pada `AssemblyPoint`, serta `ValidatorApprovalChecklist` 6 butir pada `ValidatorRepository`.
  2. Penanganan galat API terpadu (`ApiException` + interceptor `Dio`) untuk `401`, `403` (`OUT_OF_REGION_SCOPE`), `422`, dan `429` (`RATE_LIMITED`) dalam bahasa Indonesia yang jelas.
  3. Layar **Beranda (`01-Beranda` & `Web-01-Beranda`)**: banner disclaimer permanen, kartu status MAGMA verbatim (`raw_text`, atribusi `MAGMA Indonesia, PVMBG`, waktu terbit & pembaruan WIB, `FreshnessBadge`, label `Data contoh`), titik kumpul terdekat dengan ringkasan terpisah 2 status, serta state Loading, Kosong, Error, dan Offline/Cache Kedaluwarsa (`10`–`13`).
  4. Cache luring ringkasan MAGMA & titik terdekat berbasis `shared_preferences` (`OfflineHomeCache`) dengan `fetched_at` dan perhitungan kesegaran di sisi klien (> 24 jam selalu berstatus `Kedaluwarsa`, tidak pernah tampil sebagai `Terbaru`).
  5. Layar **Login / Daftar (`06-Login-Daftar`)**: mode `Masuk`, `Daftar Akun` (tanpa role, selalu `warga`), `"Lanjut Tanpa Masuk (Mode Warga)"` (baca-saja), guard rute/tombol `"Usulkan Titik"` wajib login, serta form pengajuan validator & tampilan `scopes` untuk validator.
- **Batas yang Dipatuhi:**
  - Tidak mengubah `server/` maupun `docs/design/`.
  - Tidak ada rahasia di klien; token sesi disimpan via `flutter_secure_storage`.
- **Berkas yang Dibuat / Diperbarui:**
  - Core & Cache: `app/lib/core/network/{api_error,dio_client,offline_home_cache}.dart`, `app/lib/core/routing/app_router.dart`
  - Fitur Auth, MAGMA, Points, Validator, States: `app/lib/features/auth/**`, `app/lib/features/magma_status/**`, `app/lib/features/points/**`, `app/lib/features/validator/**`, `app/lib/features/about/presentation/state_placeholder_screens.dart`
  - Pengujian & Log: `app/test/{beranda_widget_test,auth_widget_test,skeleton_unit_test}.dart`, `docs/AI_LOG.md`
- **Verifikasi:** `flutter analyze --fatal-infos`, `flutter test`, uji jalan Chrome (`flutter run -d chrome --dart-define=USE_MOCK=true`), dan CI GitHub Actions (`App CI`).

---

## Sesi 7 — 2026-12-10 (Fase 2: Peta, Titik Kumpul, Rute, Tambah Titik, Laporan)

- **Tanggal:** 2026-12-10 (WIB)
- **Alat:** Antigravity IDE (coding assistant agent)
- **Model:** Gemini 4 Hydrogen
- **Peran & Lingkup Tugas:** Flutter engineer — implementasi **Fase 2** pada branch `feature/fase-2-peta-titik` (`app/` + `docs/COMPONENTS.md` + `docs/AI_LOG.md`):
  1. Layanan lokasi (`LocationService`, `userLocationProvider`) berbasis `geolocator` dengan penanganan izin ditolak, ditolak permanen, dan GPS nonaktif serta izin platform di `AndroidManifest.xml` dan `Info.plist`.
  2. Kanvas peta OSM (`OsmMapCanvas`, `PointMapMarker`, `UserLocationMarker`) berbasis `flutter_map` + ubin `tile.openstreetmap.org` (`User-Agent` `org.sigapposko.sigap_posko`, `keepBuffer: 2`), atribusi `"© OpenStreetMap contributors"` via `AttributionBadge.osm()` (tanpa widget atribusi bawaan `flutter_map`), serta pembeda marker 2 status (ikon + border solid vs putus-putus, tanpa kata "resmi").
  3. Layar **Peta Evakuasi (`02-Peta-Evakuasi` & `Web-02-Peta-Evakuasi`)**: filter status & akses disabilitas, bottom sheet detail (Rute & Detail, tinggi min 48dp), layout split desktop >= 840dp, state loading/kosong/error/offline, serta aksi `"Usulkan Titik"` wajib login.
  4. Layar **Detail Titik & Rute (`03-Detail-Titik-Rute`)**: kapasitas, fasilitas, foto, cache luring detail titik (`OfflineHomeCache.savePointDetail`/`readPointDetail`) dengan `fetched_at` & `FreshnessBadge`, mini-map polyline dari `/route` (`foot` vs `car`), dan dialog `"Lapor Kondisi Titik"` (`POST /points/{id}/reports`, penanganan galat `401`/`403`/`422`/`429`).
  5. Layar **Tambah Titik 5 Langkah (`04a`–`04e`)**: pin lokasi OSM + geolocator, kategori & kapasitas, fasilitas, unggah foto (`image_picker`) dengan validasi klien (JPG/JPEG/PNG <= 5 MB sebagai kemudahan; validasi utama di server), dan ringkasan kirim dengan status awal `Usulan Komunitas (Menunggu Verifikasi)`.
  6. Mencatat lisensi `flutter_map`, `latlong2`, dan ubin/data OSM (`ODbL 1.0`) di `docs/COMPONENTS.md`.
- **Batas yang Dipatuhi:**
  - Tidak mengubah `server/` maupun `docs/design/`.
  - Tidak memanggil API MAGMA langsung dari klien; tanpa Google Maps/Firebase; tanpa rahasia di klien.
- **Berkas yang Dibuat / Diperbarui:**
  - Peta & Lokasi: `app/lib/features/map/data/location_service.dart`, `app/lib/features/map/presentation/{osm_map_widget,map_screen}.dart`
  - Titik, Rute, Laporan, Cache: `app/lib/features/points/domain/{assembly_point,points_repository}.dart`, `app/lib/features/points/data/{mock_points_repository,remote_points_repository,points_providers}.dart`, `app/lib/features/points/presentation/{point_detail_screen,add_point_screen}.dart`, `app/lib/core/network/offline_home_cache.dart`
  - Konfigurasi & Dokumen: `app/android/app/src/main/AndroidManifest.xml`, `app/ios/Runner/Info.plist`, `docs/COMPONENTS.md`, `docs/AI_LOG.md`
  - Pengujian: `app/test/{map_points_widget_test,skeleton_unit_test}.dart`
- **Verifikasi:** `flutter analyze --no-pub --fatal-infos` (0 isu), `flutter test --no-pub -r expanded` (16/16 lulus), `flutter build web --no-pub --dart-define=USE_MOCK=true`, dan pemeriksaan CI GitHub Actions (`App CI`).

---

## Sesi 8 — 2026-12-11 (Fase 3: Validator, Checklist, Posko, Tentang & Atribusi)

- **Tanggal:** 2026-12-11 (WIB)
- **Alat:** Antigravity IDE (coding assistant agent)
- **Model:** Gemini 4 Neon
- **Peran & Lingkup Tugas:** Flutter engineer — implementasi **Fase 3** pada branch `feature/fase-3-validator-checklist-posko` (`app/` + `docs/AI_LOG.md`):
  1. **Validator (`07-Validator` & `Web-03-Validator`)**: antrean usulan per cakupan wilayah (`scopes`), layout split desktop >= 840dp, checklist fisik 6 butir wajib (`capacity_ok`, `water_ok`, `toilet_ok`, `disability_access_ok`, `fire_protection_ok`, `hazard_distance_ok`) + catatan, tombol Setujui (dialog konfirmasi, toast, pembaruan antrean/audit), tombol Tolak (alasan wajib min. 5 karakter), tab Laporan Kondisi (`GET /validator/reports` dengan filter `open`/`resolved`), tab Riwayat Audit (`GET /validator/audit`), guard peran (khusus `validator`/`admin`, peran `warga` diarahkan ke pengajuan validator di `/auth`), dan penanganan galat `401`, `403` (`OUT_OF_REGION_SCOPE`), `422`, `429`.
  2. **Konteks Zona Bahaya**: hasil inspeksi `docs/api/openapi.yaml` memastikan endpoint hazard lookup belum tersedia, sehingga tidak ditampilkan di UI dan dilaporkan ke pengguna; butir `hazard_distance_ok` tetap penilaian manual relawan.
  3. **Checklist Kesiapsiagaan (`05-Checklist-Kesiapsiagaan`)**: tab jenis ancaman (`Erupsi`, `Gempa`, `Longsor`), strip rujukan status MAGMA verbatim (`rawText`, atribusi `MAGMA Indonesia, PVMBG`, `FreshnessBadge`, tanpa tafsir sendiri), filter kelompok rentan (`Lansia`, `Balita`, `Disabilitas`), dan progres centang tersimpan lokal via `shared_preferences`.
  4. **Posko (`08-Posko`)**: pemilihan posko, tab Logistik (masker, air bersih, obat, alat komunikasi) dan Jadwal Piket dengan input manual serta operasi `GET`/`PUT` sesuai kontrak (`PUT /posko/{id}/logistics`, `PUT /posko/{id}/shifts`).
  5. **Tentang & Atribusi (`09-Tentang-Atribusi`)**: disclaimer, catatan tegas bukan kanal peringatan resmi PVMBG/pemerintah, atribusi MAGMA & OSM, serta daftar lisensi komponen terbuka disinkronkan dari `docs/COMPONENTS.md`.
- **Batas yang Dipatuhi:**
  - Tidak mengubah `server/` maupun `docs/design/`.
  - Mode mock (`USE_MOCK=true`) tetap berjalan penuh; tidak ada rahasia di klien.
- **Berkas yang Dibuat / Diperbarui:**
  - Validator: `app/lib/features/validator/{domain/validator_repository,data/mock_validator_repository,data/remote_validator_repository,data/validator_providers,presentation/validator_screen}.dart`
  - Checklist: `app/lib/features/checklist/{data/mock_checklist_repository,data/checklist_providers,presentation/checklist_screen}.dart`
  - Posko: `app/lib/features/posko/{domain/posko_models,domain/posko_repository,data/mock_posko_repository,data/remote_posko_repository,data/posko_providers,presentation/posko_screen}.dart`
  - Tentang & Tes & Log: `app/lib/features/about/presentation/about_screen.dart`, `app/test/fase3_widget_test.dart`, `docs/AI_LOG.md`
- **Verifikasi:** `flutter analyze --no-pub --fatal-infos` (0 isu), `flutter test --no-pub -r expanded` (23/23 lulus), dan pemeriksaan CI GitHub Actions (`App CI`).

---

## Sesi 9 — 2026-12-11 (Kesiapan Integrasi, Aksesibilitas, Ketahanan, & Dokumentasi Pengumpulan)

- **Tanggal:** 2026-12-11 (WIB)
- **Alat:** Antigravity IDE (coding assistant agent)
- **Model:** Gemini 4 Neon
- **Peran & Lingkup Tugas:** Flutter & Release readiness engineer — pengerjaan `chore/integration-readiness` di `app/`, `.github/workflows/`, dan `docs/` (tanpa menyentuh `server/`, `docs/design/`, atau `docs/api/`):
  1. **Checklist & Sumber Rujukan:** Mengubah tab `"Gempa"` menjadi `"Gempa & Tsunami"`, menampilkan sumber tiap kelompok item di UI (`ChecklistGroup.source`/`displaySource`), serta menyusun `docs/CHECKLIST_SOURCES.md` (status tinjauan manusia dan daftar kekurangan konten tsunami untuk tim server).
  2. **Halaman Tentang & Lisensi Flutter:** Menambahkan tombol `"Lihat Semua Lisensi Paket Flutter"` (`showLicensePage`) di `AboutScreen` serta merapikan layout daftar lisensi agar bebas overflow pada skala teks 1.3x.
  3. **Konfigurasi Build & Mode Data Contoh:** Mengubah default `USE_MOCK` menjadi `false` pada workflow produksi (`.github/workflows/release-android.yml`, `deploy-web.yml`, `build-ios-unsigned.yml`) dengan `--dart-define=USE_MOCK` & `--dart-define=API_BASE_URL`, serta menampilkan penanda `"Mode data contoh"` di `BerandaScreen` saat `USE_MOCK=true`.
  4. **Aksesibilitas & Ketahanan:** Memastikan label teks bottom nav selalu tampil (`alwaysShow`), label semantik pada ikon navigasi, target sentuh min 48dp, memperbaiki overflow skala teks 1.3x pada `PoskoScreen` (`isExpanded: true` & `Wrap`) dan `AboutScreen`, serta menambahkan tes ketahanan (offline/backend tidak terjangkau, `429 RATE_LIMITED`, `401` token kedaluwarsa) dan tes skala teks 1.3x di `app/test/resilience_accessibility_test.dart`.
  5. **Dokumentasi Uji & Pengumpulan:** Menyusun `docs/TEST_PLAN.md` (daftar uji manual Android & Web dengan kolom hasil kosong/belum dijalankan) dan `docs/SUBMISSION.md` (kerangka dokumentasi pengumpulan lengkap dengan penanda `TODO` untuk integrasi live server).
- **Batas yang Dipatuhi:**
  - Tidak mengubah `server/`, `docs/design/`, maupun `docs/api/`.
  - Tidak mengarang hasil uji manual atau klaim teknis tanpa rujukan.
- **Berkas yang Dibuat / Diperbarui:**
  - Aplikasi & Tes: `app/lib/features/checklist/**`, `app/lib/features/about/presentation/about_screen.dart`, `app/lib/features/magma_status/presentation/beranda_screen.dart`, `app/lib/features/posko/presentation/posko_screen.dart`, `app/lib/core/routing/app_shell.dart`, `app/test/{fase3_widget_test,resilience_accessibility_test}.dart`
  - Workflow: `.github/workflows/{release-android,deploy-web,build-ios-unsigned}.yml`
  - Dokumentasi: `docs/{CHECKLIST_SOURCES,TEST_PLAN,SUBMISSION,AI_LOG}.md`
- **Verifikasi:** `flutter analyze --no-pub --fatal-infos`, `flutter test --no-pub -r expanded`, dan pemeriksaan CI GitHub Actions (`App CI`).

---

## Sesi 10 — 2026-12-11 (GitHub Pre-release APK Uji Internal `test-0.1.0-mock`)

- **Tanggal:** 2026-12-11 (WIB)
- **Alat:** Antigravity IDE (coding assistant agent)
- **Model:** Gemini 4 Neon
- **Peran & Lingkup Tugas:** Release engineer — build lokal APK mode data contoh (`USE_MOCK=true`) tanpa mengubah kode, lalu menerbitkan GitHub Pre-release `test-0.1.0-mock`:
  1. Memverifikasi PR #3, #5, #6, #7 telah ter-merge ke `main` (`b6e9d03ec03eed5628a5ca1d1f15a8db606fae1d1505e13bf5d2dac7d41a7e40`) dan `App CI` pada `main` hijau.
  2. Memasang `ndk;28.2.13676358` melalui `android.exe sdk install` dan menjalankan build lokal Flutter `3.47.9` (`Dart 3.13.7`) dengan env proxy sesi dikosongkan, `GRADLE_OPTS='-Dorg.gradle.jvmargs="-Xmx2G -XX:MaxMetaspaceSize=1G" -Dorg.gradle.daemon=false'`, serta `-P kotlin.incremental=false` (mengatasi bug path lintas drive `C:\`/`D:\` dan batas memori JVM 8 GiB tanpa mengubah kode): `flutter build apk --release --no-pub --dart-define=USE_MOCK=true` -> `app-release.apk` (`58.717.939` byte, penandatanganan debug karena `key.properties` tidak ada).
  3. Mengganti nama menjadi `sigap-posko-0.1.0-mock.apk` dan membuat `sigap-posko-0.1.0-mock.apk.sha256` (`649e74515e1c526019b714d0398772f08d4abd4db8d88a03f93c75548cfb3ed4`).
  4. Membuat tag `test-0.1.0-mock` (tidak berawalan `v`, sehingga workflow `release-android.yml` tidak terpicu) dan menerbitkan pre-release `https://github.com/NagataRafi/sigap-posko/releases/tag/test-0.1.0-mock` beserta catatan rilis berbahasa Indonesia.
- **Batas yang Dipatuhi:**
  - Tidak mengubah kode sumber aplikasi/server/desain dan tidak membuat/menyimpan keystore di repo.
  - Tidak ada rahasia (`key.properties`, keystore, `.env`) pada aset rilis.
- **Berkas yang Diperbarui:** `docs/AI_LOG.md` (via PR kecil).
- **Verifikasi:** `gh release view test-0.1.0-mock` (`isPrerelease: true`, aset APK + `.sha256`, arsip source code otomatis) dan `gh run list --workflow release-android.yml` (tidak terpicu).

---

## Sesi 11 — 2026-12-11 (Fase 4: Rute Evakuasi Fallback & Lapisan Bahaya WMS MAGMA)

- **Tanggal:** 2026-12-11 (WIB)
- **Alat:** Antigravity IDE (coding assistant agent)
- **Model:** Gemini 4 Hydrogen
- **Peran & Lingkup Tugas:** Flutter engineer — implementasi **Fase 4** pada branch `feature/fase-4-rute-wms` (`app/`, `docs/`, `.github/workflows/`, tanpa menyentuh `server/`, `docs/design/`, atau `docs/api/`):
  1. **Rute Evakuasi (`03-Detail-Titik-Rute` & tombol `Rute`):**
     - Mode mock menampilkan polyline contoh + label `"Data contoh"`.
     - Mode remote memakai `/route`; jika gagal (error/timeout/429), otomatis fallback ke garis lurus putus-putus (`StrokePattern.dashed`) + jarak perkiraan Haversine dengan label tegas **"Jarak garis lurus, rute tidak tersedia"** dan tombol `"Coba Muat Ulang Rute"`.
     - Tombol `"Rute"` di bottom sheet peta, sidebar desktop peta, dan header Detail Titik membuka/menggulir fokus ke bagian rute (`focusRoute`), menampilkan atribusi OSM serta nama layanan rute saat tersedia.
  2. **Lapisan Bahaya WMS (`pmbgi`, WMS 1.1.1, tanpa `GetCapabilities`):**
     - Konfigurasi `--dart-define=WMS_BASE_URL` di `AppConfig` dan workflow build (default `https://vsi.esdm.go.id/data/api/public/geohazard/map-layer/wms`, aman dialihkan ke proksi server untuk Web/CORS).
     - Katalog 7 layer termasuk `pmbgi:prakiraan_{tahun}_{bulan}` (bulan tanpa nol di depan dari tanggal berjalan).
     - Tombol `"Lapisan Bahaya"` di `MapScreen` (bottom sheet pada mobile, panel samping pada desktop/web): pilihan radio 1 layer aktif (default **MATI**), slider transparansi (`Opacity`), legenda `GetLegendGraphic` (`image/png`), atribusi `"Sumber: MAGMA Indonesia, PVMBG"`, disclaimer `"Bukan kanal peringatan resmi"`, batas zoom wajar (5–15), cache tile `BuiltInMapCachingProvider` (TTL 1 jam), tanpa prefetch/polling, serta sembunyikan otomatis dengan pesan jelas jika gagal muat.
     - Pemeriksaan header HTTP terhadap `vsi.esdm.go.id` dari lingkungan lokal mengembalikan `403 Forbidden` tanpa header `Access-Control-Allow-Origin` -> didokumentasikan bahwa Web memerlukan proksi server via `WMS_BASE_URL`.
  3. **Pengujian & Dokumentasi:** Menambahkan unit & widget test offline memakai stub `TileProvider` (`app/test/fase4_rute_wms_test.dart`), memperbarui `docs/COMPONENTS.md` dan `docs/AI_LOG.md`.
- **Batas yang Dipatuhi:**
  - Tidak mengubah `server/`, `docs/design/`, atau `docs/api/`.
  - Pengujian tidak memanggil jaringan asli.
- **Berkas yang Dibuat / Diperbarui:**
  - `app/lib/core/config/app_config.dart`, `app/lib/core/routing/app_router.dart`
  - `app/lib/features/points/{domain/assembly_point,data/mock_points_repository,data/remote_points_repository,data/points_providers,presentation/point_detail_screen}.dart`
  - `app/lib/features/map/{domain/wms_hazard_layer,data/hazard_layer_provider,presentation/hazard_layer_panel,presentation/osm_map_widget,presentation/map_screen}.dart`
  - `.github/workflows/{release-android,deploy-web,build-ios-unsigned}.yml`
  - `app/test/fase4_rute_wms_test.dart`, `docs/{COMPONENTS,AI_LOG}.md`
- **Verifikasi:** `flutter analyze --no-pub --fatal-infos`, `flutter test --no-pub -r expanded`, uji `flutter run -d chrome` / web build, dan pemeriksaan CI GitHub Actions (`App CI`).

---

## Sesi 12 — 2026-12-13 (`fix/real-magma-client`)

- **Tanggal:** 2026-12-13 (WIB)
- **Alat:** Antigravity IDE (coding assistant agent)
- **Model:** Gemini 4 Hydrogen
- **Ringkasan:** Perbaikan `RealMagmaClient` (path login `/api/login/stakeholder` via query param, token persisten `MagmaTokenStore`, mapper `/api/v2/volcano/var`, logging tersanitasi tanpa query string/`secret_key`, shared `httpx.AsyncClient` + header browser + warmup WAF), penambahan fallback `SnapshotMagmaClient` (`MAGMA_MODE=snapshot` + `POST /api/v1/admin/magma/snapshot`), serta penguncian `MAGMA_MODE=mock` di `server/tests/conftest.py`. Implementasi selesai dan lulus uji otomatis (29 tes), namun verifikasi live terhambat WAF ESDM (`HTTP 403`, termasuk dari runner GitHub Actions `ubuntu-latest`) — telah dilaporkan ke panitia.
