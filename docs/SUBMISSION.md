# Dokumentasi Pengumpulan — SIGAP-Posko

> **Status dokumen:** Kerangka siap integrasi. Bagian bertanda `TODO` wajib dilengkapi setelah integrasi backend server & uji perangkat selesai dijalankan.

---

## 1. Nama dan Deskripsi Aplikasi

- **Nama Aplikasi:** **SIGAP-Posko** (*Sistem Informasi Geografis & Aksi Kesiapsiagaan Posko Komunitas*)
- **Deskripsi Singkat:** Aplikasi lintas platform (Android & Web, berbasis Flutter + FastAPI) untuk membantu warga dan relawan lokal mengakses ringkasan informasi aktivitas geologi dari MAGMA Indonesia (PVMBG), memetakan dan memverifikasi titik kumpul evakuasi komunitas secara transparan, menghitung rute evakuasi, menyiapkan daftar periksa kesiapsiagaan inklusif (termasuk kelompok rentan), serta mencatat logistik dan jadwal piket posko secara sederhana.
- **Identitas Independen:** SIGAP-Posko adalah aplikasi komunitas independen dan **bukan kanal peringatan resmi** PVMBG, Badan Geologi, Kementerian ESDM, BMKG, maupun BNPB/BPBD.

---

## 2. Permasalahan yang Diselesaikan

1. **Kesenjangan informasi titik kumpul tingkat lokal:** Warga di daerah rawan bencana sering mengetahui status aktivitas gunung api/geologi, tetapi belum memiliki peta titik kumpul terdekat yang memuat informasi kapasitas, ketersediaan air bersih, MCK, dan aksesibilitas disabilitas.
2. **Kebutuhan pembedaan status verifikasi yang jujur:** Data usulan warga perlu dibedakan secara tegas (ikon, pola border, dan label) dari titik yang sudah diperiksa langsung di lapangan oleh relawan lokal, tanpa pernah mengklaim sebagai penetapan "resmi" pemerintah.
3. **Koordinasi kesiapsiagaan & posko sederhana:** Relawan posko membutuhkan pencatatan stok logistik (masker, air, obat, alat komunikasi) dan jadwal piket yang ringan serta dapat diakses dari ponsel maupun desktop.

---

## 3. Fitur Utama dan Cara Kerja

1. **Beranda (`01-Beranda` / `Web-01`):** Menampilkan banner disclaimer permanen, ringkasan status dari backend `/api/v1/magma/status` (teks verbatim `raw_text`, atribusi `MAGMA Indonesia, PVMBG`, waktu terbit/pembaruan WIB, penanda kesegaran `Terbaru`/`Cache`/`Kedaluwarsa`), ringkasan titik kumpul terdekat (terpisah antara `Usulan Komunitas` dan `Terverifikasi Relawan`), serta cache luring (`shared_preferences`).
2. **Peta Evakuasi & Rute (`02-Peta-Evakuasi` / `Web-02` & `03-Detail-Titik-Rute`):** Peta berbasis `flutter_map` + ubin OpenStreetMap (`© OpenStreetMap contributors`) tanpa Google Maps/Firebase, filter status & akses disabilitas, geolokasi pengguna dengan penanganan izin, detail fasilitas titik, rute polyline (`/api/v1/route`) mode jalan kaki & kendaraan, cache luring detail titik, dan laporan kondisi titik (`POST /api/v1/points/{id}/reports`).
3. **Usulan Titik Kumpul 5 Langkah (`04a`–`04e`):** Wajib login; warga dapat menandai pin di peta, mengisi kategori/kapasitas/fasilitas, mengunggah foto (validasi klien JPG/JPEG/PNG <= 5 MB sebagai kemudahan; validasi utama di server), dan mengirim titik berstatus awal `Usulan Komunitas (Menunggu Verifikasi)`.
4. **Panel Validator (`07-Validator` / `Web-03`):** Khusus peran `validator`/`admin` (warga diarahkan ke pengajuan peran validator). Memuat antrean usulan sesuai cakupan wilayah (`validator_scope`), pemeriksaan checklist fisik wajib 6 butir (`capacity_ok`, `water_ok`, `toilet_ok`, `disability_access_ok`, `fire_protection_ok`, `hazard_distance_ok`), persetujuan/penolakan tercatat ke log audit (`GET /api/v1/validator/audit`), dan daftar laporan kondisi (`GET /api/v1/validator/reports`).
5. **Checklist Kesiapsiagaan (`05-Checklist-Kesiapsiagaan`):** Tab jenis ancaman (`Erupsi`, `Gempa & Tsunami`, `Longsor`), rujukan status MAGMA verbatim tanpa tafsir sendiri, filter kelompok rentan (`Lansia`, `Balita`, `Disabilitas`), tampilan sumber kelompok, dan penyimpanan progres centang lokal.
6. **Posko (`08-Posko`):** Pencatatan manual stok logistik (masker, air bersih, obat, alat komunikasi) dan jadwal piket relawan (`GET`/`PUT` `/api/v1/posko/{id}/logistics` dan `/shifts`).
7. **Tentang & Atribusi (`09-Tentang-Atribusi`):** Disclaimer, pernyataan bukan kanal resmi PVMBG, atribusi data & peta, daftar lisensi dari `docs/COMPONENTS.md`, serta tautan ke halaman lisensi bawaan Flutter (`showLicensePage`).

---

## 4. Pemanfaatan API MAGMA Indonesia (PVMBG)

- **Arsitektur akses:** Seluruh akses ke MAGMA Indonesia dilakukan **hanya dari sisi server** (`server/`), tidak pernah langsung dari aplikasi klien Flutter. Tidak ada kredensial atau token MAGMA yang disimpan di klien.
- **Aturan tampilan data:** Setiap tampilan data MAGMA menyertakan atribusi `MAGMA Indonesia, PVMBG`, waktu terbit/pembaruan, penanda kesegaran (`Terbaru`/`Cache`/`Kedaluwarsa`), serta menampilkan teks status apa adanya (`raw_text`) tanpa skala atau tafsir baru.
- **TODO (Lengkapi setelah integrasi backend server selesai):**
  - [ ] Catat daftar endpoint MAGMA Open API V2 yang terintegrasi secara aktual pada backend `server/`.
  - [ ] Catat konfigurasi TTL cache server, ambang batas `stale`, dan mekanisme pembatasan frekuensi login/request sesuai ketentuan batas laju MAGMA.
  - [ ] Lampirkan bukti uji integrasi end-to-end (`USE_MOCK=false`) dari backend ke klien Android & Web.

---

## 5. Teknologi yang Digunakan

- **Klien (Android & Web):** Flutter `3.47.9` (stable), Dart `3.13.7`, `material_ui`, `flutter_riverpod`, `go_router`, `dio`, `flutter_map` + `latlong2` (ubin OpenStreetMap), `geolocator`, `image_picker`, `flutter_secure_storage`, `shared_preferences`, Font Inter (OFL 1.1 lokal).
- **Backend (`server/`):** Python, FastAPI, SQLAlchemy, Alembic, PostgreSQL (lihat `docs/ARCHITECTURE.md` dan `docs/api/openapi.yaml`).
- **CI/CD & Keamanan:** GitHub Actions (`app-ci.yml`, `server-ci.yml`, `release-android.yml`, `deploy-web.yml`, `build-ios-unsigned.yml`), `flutter analyze --fatal-infos`, `flutter test`, `OSV-Scanner`, `pip-audit`.

---

## 6. Petunjuk Instalasi dan Penggunaan

### a. Menjalankan Backend Lokal (`docker compose`)
```bash
# Dari root repository
docker compose up --build
# API tersedia di http://localhost:8000/api/v1 (OpenAPI di /docs)
```

### b. Menjalankan Aplikasi Flutter (Pengembangan)
```bash
cd app
flutter pub get

# Mode simulasi / mock data
flutter run -d chrome --dart-define=USE_MOCK=true

# Mode terhubung ke backend lokal/produksi
flutter run -d chrome --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=http://localhost:8000/api/v1
```

### c. Build APK Release & Web Produksi
- **Android APK Release:** Otomatis saat tag `v*` melalui `.github/workflows/release-android.yml` (`USE_MOCK=false` secara default, ditandatangani dengan keystore dari GitHub Secrets; lihat `docs/RELEASE.md`). Build lokal:
  ```bash
  cd app
  flutter build apk --release --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=<URL_API_PRODUKSI>
  ```
- **Web Produksi:** Otomatis pada branch `main` atau `workflow_dispatch` melalui `.github/workflows/deploy-web.yml` (`USE_MOCK=false` secara default, target Cloudflare Pages / GitHub Pages). Build lokal:
  ```bash
  cd app
  flutter build web --release --base-href / --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=<URL_API_PRODUKSI>
  ```

---

## 7. Tautan Repositori

- **GitHub:** https://github.com/NagataRafi/sigap-posko

---

## 8. Asisten AI yang Dipakai dan Kegunaannya

Seluruh sesi penggunaan asisten AI dicatat secara kronologis di [`docs/AI_LOG.md`](AI_LOG.md), meliputi:
- **Alat:** Antigravity IDE (coding assistant agent)
- **Kegunaan:** Penyusunan kerangka aplikasi Flutter, migrasi `material_ui`, revisi kontrak API v2 (`openapi.yaml` + stub/model backend), penyusunan pipeline rilis CI/CD, implementasi Fase 1–3 klien Flutter, penulisan pengujian otomatis (widget & unit test), serta penyusunan dokumentasi teknis dan kesiapan integrasi.

---

## 9. Daftar Komponen & Lisensi

Daftar lengkap komponen pihak ketiga, versi, sumber, dan lisensi (termasuk OpenStreetMap `ODbL 1.0`, Font Inter `OFL 1.1`, serta seluruh paket Flutter & backend) tercantum di [`docs/COMPONENTS.md`](COMPONENTS.md) dan dapat diakses langsung di dalam aplikasi melalui halaman **Tentang & Atribusi** (`showLicensePage`).

---

## 10. Hasil Audit Dependensi

- **Klien Flutter (`app/pubspec.lock`):** Diaudit otomatis di CI pada setiap PR melalui `OSV-Scanner` (`google/osv-scanner-action/osv-scanner-action@v2.7.1`, job `osv-scan` di `.github/workflows/app-ci.yml`) dengan laporan diunggah sebagai artefak `osv-pubspec-lock-report`. Status pada PR terakhir: **pass**.
- **Backend Python (`server/`):** Diaudit melalui `pip-audit` pada `.github/workflows/server-ci.yml`.
- **TODO:** Cantumkan ringkasan tanggal & hasil audit final (`pip-audit` & `OSV-Scanner`) pada commit rilis terakhir sebelum pengumpulan.

---

## 11. Batasan yang Diketahui

1. **iOS belum diuji di perangkat fisik:** Hanya tersedia workflow manual `.github/workflows/build-ios-unsigned.yml` (`workflow_dispatch`, macOS runner) untuk menghasilkan IPA tanpa tanda tangan (sideload terbatas; lihat `docs/RELEASE.md`).
2. **Uji perangkat Android fisik belum dijalankan pada tahap ini:** Emulator Android tidak tersedia di lingkungan pengembangan lokal; seluruh kasus uji perangkat fisik telah didokumentasikan di [`docs/TEST_PLAN.md`](TEST_PLAN.md) untuk dijalankan sebelum rilis final.
3. **Konten checklist tsunami & endpoint hazard lookup menunggu tim server:**
   - `server/app/data/checklists.json` belum memuat item khusus tsunami (daftar kekurangan tercatat di [`docs/CHECKLIST_SOURCES.md`](CHECKLIST_SOURCES.md)).
   - Endpoint pencarian zona bahaya (`hazard lookup`) belum ada di `docs/api/openapi.yaml`, sehingga penilaian `hazard_distance_ok` pada Panel Validator sepenuhnya manual oleh relawan.
4. **Integrasi live MAGMA Open API V2 pada backend:** Menunggu penyelesaian integrasi sisi server (`TODO` pada Bagian 4).
