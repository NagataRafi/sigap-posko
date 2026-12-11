# Daftar Komponen & Lisensi — SIGAP-Posko Server

Dokumen ini mencatat seluruh dependensi backend, alat pengembangan/audit, serta layanan infrastruktur terpisah beserta versi terpin, sumber, dan lisensinya sesuai aturan kompetisi open source.

> **Keputusan Lisensi Proyek:** Berkas `LICENSE` belum dibuat karena lisensi akhir repositori masih menunggu keputusan tim/manusia. Seluruh pustaka Python runtime yang dipilih di bawah ini berlisensi permisif (tanpa GPL/LGPL di kode Python) agar fleksibel terhadap pilihan lisensi akhir proyek.

---

## 1. Dependensi Runtime Python (`server/requirements.txt`)

| Paket | Versi | Sumber | Lisensi | Catatan Kepatuhan |
| :--- | :--- | :--- | :--- | :--- |
| `fastapi` | `0.165.2` | https://github.com/fastapi/fastapi | MIT | Aman (permisif) |
| `uvicorn[standard]` | `0.56.0` | https://github.com/Kludex/uvicorn | BSD-3-Clause | Aman (permisif) |
| `starlette` *(transitif FastAPI)* | `1.10.0` | https://github.com/Kludex/starlette | BSD-3-Clause | Aman (permisif) |
| `pydantic` | `2.14.4` | https://github.com/pydantic/pydantic | MIT | Aman (permisif) |
| `pydantic-settings` | `2.16.4` | https://github.com/pydantic/pydantic-settings | MIT | Aman (permisif) |
| `email-validator` | `2.4.0` | https://github.com/JoshData/python-email-validator | Unlicense | Aman (domain publik) |
| `SQLAlchemy` | `2.1.10` | https://www.sqlalchemy.org | MIT | Aman (permisif) |
| `asyncpg` | `0.32.0` | https://github.com/MagicStack/asyncpg | Apache-2.0 | Dipilih sebagai driver async murni (menghindari `psycopg2`/LGPL) |
| `GeoAlchemy2` | `0.21.0` | https://geoalchemy-2.readthedocs.io | MIT | Aman (permisif) |
| `alembic` | `1.20.1` | https://alembic.sqlalchemy.org | MIT | Aman (permisif) |
| `greenlet` | `3.5.6` | https://greenlet.readthedocs.io | MIT AND PSF-2.0 | Diperlukan SQLAlchemy async |
| `python-multipart` | `0.0.34` | https://github.com/Kludex/python-multipart | Apache-2.0 | Untuk unggahan multipart foto |
| `pillow` | `13.0.0` | https://python-pillow.org | MIT-CMU | Validasi & encode ulang JPEG/PNG |
| `PyJWT` | `2.15.1` | https://github.com/jpadilla/pyjwt | MIT | Token JWT aplikasi |
| `argon2-cffi` | `25.1.0` | https://argon2-cffi.readthedocs.io | MIT | Hashing kata sandi Argon2id |
| `httpx` | `0.29.0` | https://github.com/encode/httpx | BSD-3-Clause | Klien HTTP async (proksi MAGMA & rute) |
| `python-dotenv` | `1.2.4` | https://github.com/theskumar/python-dotenv | BSD-3-Clause | Pembacaan `.env` lokal |
| `PyYAML` | `6.0.4` | https://pyyaml.org | MIT | Pengujian kontrak `openapi.yaml` |
| `certifi` *(transitif httpx)* | `2026.11.20` | https://github.com/certifi/python-certifi | **MPL-2.0** | Copyleft lemah tingkat berkas (tidak menular ke kode aplikasi; tinjau jika perlu) |

> **Pemeriksaan GPL/LGPL di Python Runtime:** **Tidak ada** paket berlisensi GPL atau LGPL pada pohon dependensi Python (`requirements.txt`).

---

## 2. Dependensi Pengujian, Lint, & Audit (`server/requirements-dev.txt`)

| Paket | Versi | Sumber | Lisensi | Kegunaan |
| :--- | :--- | :--- | :--- | :--- |
| `pytest` | `9.2.0` | https://docs.pytest.org | MIT | Unit & contract test |
| `pytest-asyncio` | `1.5.0` | https://github.com/pytest-dev/pytest-asyncio | Apache-2.0 | Pengujian coroutine async |
| `ruff` | `0.17.6` | https://docs.astral.sh/ruff | MIT | Linter & formatter Python |
| `pip-audit` | `2.10.1` | https://pypi.org/project/pip-audit | Apache-2.0 | Audit kerentanan dependensi |

---

## 3. Layanan Infrastruktur & Image Kontainer (Terpisah, Tidak Di-link)

Komponen berikut berjalan sebagai **proses/kontainer terpisah** yang diakses melalui protokol jaringan (TCP/PostgreSQL atau HTTP), **bukan** di-link ke dalam kode sumber backend. Tetap ditandai untuk keputusan peninjauan manusia:

| Komponen | Versi / Tag | Sumber | Lisensi | Status Peninjauan Manusia |
| :--- | :--- | :--- | :--- | :--- |
| **PostgreSQL** | `16` | https://www.postgresql.org | PostgreSQL License | Aman (permisif, layanan terpisah) |
| **PostGIS** *(dalam image `postgis/postgis:16-3.4`)* | `3.4` | https://postgis.net | **GPL-2.0-or-later** *(GEOS: **LGPL-2.1-or-later**, PROJ/GDAL: MIT)* | **[PERLU KONFIRMASI MANUSIA]** Berjalan sebagai layanan database terpisah melalui protokol wire PostgreSQL, tidak di-link ke kode server Python. |
| **Python 3.12 Base Image** (`python:3.12-slim`) | `3.12-slim` | https://hub.docker.com/_/python | PSF-2.0 + paket sistem Debian (termasuk glibc **LGPL-2.1+**, utilitas GNU **GPL-3.0**) | **[PERLU KONFIRMASI MANUSIA]** Lingkungan runtime kontainer standar; tidak didistribusikan sebagai kode sumber aplikasi. |
| **OSRM / OpenRouteService** *(rencana proksi rute)* | eksternal | https://project-osrm.org / https://openrouteservice.org | BSD-2-Clause (OSRM) / Apache-2.0 (ORS); data peta ODbL (`© OpenStreetMap contributors`) | Dipanggil via HTTP proxy; wajib mencantumkan atribusi `© OpenStreetMap contributors`. |

---

## 4. Ringkasan Penandaan GPL / LGPL untuk Keputusan Manusia

1. **PostGIS (`GPL-2.0-or-later`) & GEOS (`LGPL-2.1-or-later`)**: digunakan murni sebagai layanan database terpisah lewat Docker Compose (`postgis/postgis:16-3.4`), bukan pustaka yang di-link ke dalam kode backend.
2. **Paket sistem kontainer Debian (`LGPL`/`GPL`)**: hanya ada di dalam image dasar `python:3.12-slim` untuk menjalankan Python dan pustaka sistem Pillow (`libjpeg62-turbo`, `libpng16-16`, `zlib1g`).
3. **`certifi` (`MPL-2.0`)**: dependensi transitif bundel sertifikat CA untuk `httpx` (copyleft tingkat berkas, aman digunakan tanpa memengaruhi lisensi proyek).
4. **Tidak ada layanan proprietary / Firebase** yang digunakan pada seluruh arsitektur backend.

---

## 5. Dependensi Klien Flutter (`app/pubspec.yaml`)

Seluruh paket klien Flutter yang dipilih bersifat open source dengan lisensi permisif (**MIT**, **BSD-3-Clause**, **Apache-2.0**) serta font berlisensi terbuka (**SIL OFL 1.1**). **Tidak menggunakan Google Maps dan tidak menggunakan Firebase.**

| Paket / Aset | Versi Terpasang | Sumber | Lisensi | Catatan Kepatuhan |
| :--- | :--- | :--- | :--- | :--- |
| `material_ui` | `1.13.0` | https://github.com/flutter/packages/tree/main/packages/material_ui | BSD-3-Clause | Pustaka Material Design resmi terpisah (menggantikan `package:flutter/material.dart` yang deprecated sejak Flutter 3.47/3.50) |
| `flutter_riverpod` | `3.5.0` | https://github.com/rrousselGit/riverpod | MIT | Manajemen state & dependency injection (sudah mendukung `material_ui`) |
| `go_router` | `18.2.0` | https://github.com/flutter/packages/tree/main/packages/go_router | BSD-3-Clause | Routing deklaratif mobile (01–13) & web (sudah mendukung `material_ui`) |
| `dio` | `5.11.1` | https://github.com/cfug/dio | MIT | Klien HTTP menuju backend SIGAP-Posko |
| `flutter_map` | `8.4.0` | https://github.com/fleaflet/flutter_map | BSD-3-Clause | Peta berbasis OpenStreetMap & lapisan WMS 1.1.1 (`WMSTileLayerOptions` + `BuiltInMapCachingProvider` TTL 1 jam). Catatan: `SimpleAttributionWidget`/`RichAttributionWidget` masih memakai `flutter/material.dart` lama; gunakan `AttributionBadge.osm()` milik aplikasi |
| `latlong2` | `0.10.1` | https://github.com/ThexXTURBOXx/dart-latlong | Apache-2.0 | Kalkulasi koordinat lintang/bujur & jarak Haversine garis lurus fallback untuk `flutter_map` |
| **Ubin & Data Peta OpenStreetMap** | `tile.openstreetmap.org` | https://www.openstreetmap.org/copyright | **ODbL 1.0** (`© OpenStreetMap contributors`) | Sumber ubin peta standar (`User-Agent: org.sigapposko.sigap_posko`, cache wajar tanpa prefetch massal, atribusi wajib `© OpenStreetMap contributors`) |
| **Lapisan Peta Bahaya WMS PVMBG** | `WMS 1.1.1` (`pmbgi`) | https://vsi.esdm.go.id/data/api/public/geohazard/map-layer/wms | Data publik PVMBG (`Sumber: MAGMA Indonesia, PVMBG`) | Overlay opsional (default MATI, tanpa `GetCapabilities`, batas zoom 5–15, `GetLegendGraphic` PNG, dapat dialihkan via `--dart-define=WMS_BASE_URL=...` untuk proksi Web/CORS) |
| `geolocator` | `14.2.0` | https://github.com/baseflow/flutter-geolocator | MIT | Lokasi perangkat (`[CATATAN]`: di Android, pertimbangkan `forceAndroidLocationManager: true` agar tidak bergantung pada Google Play Services) |
| `image_picker` | `1.2.4` | https://github.com/flutter/packages/tree/main/packages/image_picker | BSD-3-Clause | Pemilihan foto lapangan titik kumpul |
| `flutter_secure_storage` | `11.2.0` | https://github.com/mogol/flutter_secure_storage | BSD-3-Clause | Penyimpanan aman JWT sesi pengguna di klien |
| `shared_preferences` | `2.5.6` | https://github.com/flutter/packages/tree/main/packages/shared_preferences | BSD-3-Clause | Cache luring sederhana berbasis key-value |
| `cupertino_icons` | `1.0.9` | https://github.com/flutter/packages/tree/main/third_party/packages/cupertino_icons | MIT | Ikon bawaan platform iOS/Cupertino |
| `flutter_lints` *(dev)* | `6.0.0` | https://github.com/flutter/packages/tree/main/packages/flutter_lints | BSD-3-Clause | Aturan lint statis Dart/Flutter |
| **Font `Inter`** *(aset lokal `app/assets/fonts/inter/`)* | `4.1` | https://github.com/rsms/inter | SIL OFL 1.1 | Tipografi utama (`Regular`, `Medium`, `SemiBold`, `Bold` + `OFL.txt`) |

> **Pemeriksaan Kepatuhan Klien Flutter:** **Tidak ada** paket GPL/LGPL, **tidak ada** Google Maps SDK, **tidak ada** Firebase SDK, dan **tidak ada** kredensial MAGMA di sisi klien.

---

## 6. Alat CI/CD & Keamanan Rilis (`.github/workflows/`)

| Komponen / Action | Versi | Sumber | Lisensi | Kegunaan |
| :--- | :--- | :--- | :--- | :--- |
| `google/osv-scanner-action` | `v2.7.1` | https://github.com/google/osv-scanner-action | Apache-2.0 | Pemindaian kerentanan `app/pubspec.lock` (laporan artefak `osv-report.json`) |
| `subosito/flutter-action` | `v2` | https://github.com/subosito/flutter-action | MIT | Penyiapan SDK Flutter terpin (`3.47.9`, `stable`) |
| `softprops/action-gh-release` | `v2` | https://github.com/softprops/action-gh-release | MIT | Publikasi GitHub Release & lampiran APK bertanda tangan saat tag `v*` |
| `cloudflare/wrangler-action` | `v3` | https://github.com/cloudflare/wrangler-action | Apache-2.0 | Alternatif deploy web ke Cloudflare Pages untuk repository private |
