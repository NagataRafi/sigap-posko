# Sumber Checklist Kesiapsiagaan & Daftar Kekurangan Konten

Dokumen ini mencatat sumber rujukan tiap kelompok item pada fitur **Checklist Kesiapsiagaan** (`GET /api/v1/checklists` dari `server/app/data/checklists.json` dan data mock klien), status tinjauan manusia, serta kekurangan konten **tsunami** untuk dilengkapi oleh tim server.

> **Prinsip kepatuhan:** Aplikasi ini tidak menambahkan klaim teknis, ambang batas bahaya, atau instruksi evakuasi yang tidak memiliki rujukan resmi. Semua item di bawah ini bersifat panduan kesiapsiagaan komunitas dan wajib ditinjau manusia sebelum rilis produksi.

---

## 1. Status Sumber & Tinjauan Item Saat Ini (`server/app/data/checklists.json`)

| Kelompok (`hazard`) | Label Tab UI | Item ID | Ringkasan Item | Rujukan Umum yang Dituju | Status Tinjauan Manusia |
|---|---|---|---|---|---|
| `erupsi` | Erupsi | `erupsi-masker-kacamata` | Masker N95/medis & kacamata pelindung abu | PVMBG / BNPB (Buku Saku Tanggap Tangkas Tangguh) | **Perlu tinjauan manusia** (verifikasi tautan dokumen resmi) |
| `erupsi` | Erupsi | `erupsi-dokumen-tas` | Dokumen penting dalam kantong kedap air di tas siaga | BNPB (Panduan Tas Siaga Bencana) | **Perlu tinjauan manusia** |
| `erupsi` | Erupsi | `erupsi-lansia-obat` | Cadangan obat rutin & alat bantu jalan lansia | BNPB / Kemenkes (Kesiapsiagaan Kelompok Rentan) | **Perlu tinjauan manusia** (konfirmasi durasi cadangan obat 7 hari) |
| `erupsi` | Erupsi | `erupsi-balita-kebutuhan` | Kebutuhan bayi/balita & masker ukuran anak | BNPB / Kemenkes | **Perlu tinjauan manusia** |
| `erupsi` | Erupsi | `erupsi-disabilitas-akses` | Rute titik kumpul ramah disabilitas & pendamping | BNPB (Inklusi Disabilitas dalam Penanggulangan Bencana) | **Perlu tinjauan manusia** |
| `gempa` | Gempa & Tsunami | `gempa-tas-air` | Air minum kemasan, senter, peluit, baterai cadangan | BNPB (Buku Saku Tanggap Tangkas Tangguh) | **Perlu tinjauan manusia** (konfirmasi angka 3 liter/orang) |
| `gempa` | Gempa & Tsunami | `gempa-jalur-keluar` | Jalur keluar bebas hambatan & pintu mudah dibuka | BNPB / BMKG | **Perlu tinjauan manusia** |
| `gempa` | Gempa & Tsunami | `gempa-identitas-balita` | Kartu/gelang kontak darurat untuk balita | BNPB | **Perlu tinjauan manusia** |
| `longsor` | Longsor | `longsor-pantau-retakan` | Pemantauan retakan tanah, pintu macet, air keruh | PVMBG (Badan Geologi) / BNPB | **Perlu tinjauan manusia** |
| `longsor` | Longsor | `longsor-evakuasi-dini` | Evakuasi lebih awal sebelum hujan lebat berkepanjangan | PVMBG / BNPB | **Perlu tinjauan manusia** |

---

## 2. Daftar Kekurangan Konten Tsunami (Untuk Diisi Tim Server)

Pada `server/app/data/checklists.json` saat ini, kelompok `hazard: "gempa"` **belum memuat item kesiapsiagaan tsunami** (hanya 3 item gempa bumi umum). Tab di aplikasi Flutter sudah disesuaikan menjadi **"Gempa & Tsunami"** (memuat data dari kelompok `gempa` / `earthquake-tsunami`).

Tim server disarankan melengkapi `server/app/data/checklists.json` (dengan tetap merujuk panduan resmi BNPB/BMKG) untuk butir-butir berikut:

1. **Pemetaan jalur & tempat evakuasi tinggi (pesisir):** Mengetahui lokasi dataran tinggi / bangunan evakuasi sementara (TES) terdekat dari rumah atau tempat kerja di wilayah pesisir. *(Rujukan target: BNPB / BMKG)*
2. **Kesiapan evakuasi mandiri pasca gempa kuat di pesisir:** Menyiapkan langkah evakuasi segera menjauhi pantai menuju tempat tinggi jika merasakan gempa kuat/lama di daerah pesisir tanpa menunggu peringatan lanjutan, sambil tetap memantau kanal resmi BMKG/BPBD. *(Rujukan target: BMKG InaTEWS / BNPB)*
3. **Tas siaga cepat & alas kaki pelindung:** Menyimpan alas kaki tertutup dan tas siaga ringan di dekat pintu keluar agar dapat langsung dibawa saat evakuasi cepat. *(Rujukan target: BNPB)*
4. **Rencana pendampingan kelompok rentan pesisir (`lansia`, `balita`, `disabilitas`):** Menentukan pendamping, alat bantu mobilitas, dan titik temu keluarga di area tinggi yang aman. *(Rujukan target: BNPB)*
5. **Penambahan field `source` pada skema `ChecklistGroup`:** Menambahkan properti `source` (string, mis. `"BNPB — Buku Saku Tanggap Tangkas Tangguh"`) pada setiap grup di `checklists.json` agar aplikasi Flutter menampilkan sumber resmi langsung dari backend tanpa fallback statis. *(Klien Flutter sudah siap membaca field opsional `source` dari respons JSON `GET /api/v1/checklists`.)*
