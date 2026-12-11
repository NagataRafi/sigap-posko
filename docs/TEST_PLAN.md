# Rencana Uji Manual (Android & Web) — SIGAP-Posko

Dokumen ini berisi daftar kasus uji manual sebelum rilis/pengumpulan pada **HP Android** dan **Web Browser**.  
**Catatan:** Kolom hasil sengaja dibiarkan kosong (`Belum dijalankan`) dan hanya boleh diisi setelah pengujian benar-benar dijalankan pada perangkat/browser target.

---

## A. Uji Manual pada HP Android (APK Release / Debug)

Prasyarat uji:
- Build APK dengan `--dart-define=USE_MOCK=false --dart-define=API_BASE_URL=<URL_BACKEND>` (atau `USE_MOCK=true` untuk uji tampilan luring/mock).
- Perangkat Android fisik dengan GPS, kamera, galeri foto, dan akses internet.

| ID | Area | Langkah Pengujian | Hasil yang Diharapkan | Hasil (`Pass`/`Fail`/`Blocked`) | Penguji & Tanggal | Catatan |
|---|---|---|---|---|---|---|
| AND-01 | Beranda & Mode Data | Buka aplikasi pada mode `USE_MOCK=true` lalu bandingkan dengan `USE_MOCK=false`. | Pada `USE_MOCK=true` muncul penanda **"Mode data contoh"**; pada `USE_MOCK=false` penanda tersebut tidak tampil dan data diambil dari server. Banner disclaimer & atribusi MAGMA selalu tampil. | Belum dijalankan | | |
| AND-02 | Izin Lokasi (Tolak / Izinkan) | Buka tab **Peta**, tekan tombol **Lokasi Saya**. Uji skenario: (a) Tolak izin, (b) Tolak permanen, (c) GPS nonaktif, (d) Izinkan. | Pesan berbahasa Indonesia muncul jelas tanpa crash; pada tolak permanen/GPS mati tersedia tombol **Pengaturan**; saat diizinkan marker posisi pengguna tampil dan peta berpindah. | Belum dijalankan | | |
| AND-03 | Peta, Filter, & Atribusi OSM | Uji filter `Semua`, `Terverifikasi Relawan`, `Usulan Komunitas`, `Akses Disabilitas`, dan ketuk marker. | Marker berbeda ikon & border (solid vs putus-putus), atribusi `© OpenStreetMap contributors` tampil lewat `AttributionBadge.osm()`, bottom sheet detail muncul dengan tombol `Rute` & `Detail`. | Belum dijalankan | | |
| AND-04 | Detail Titik & Rute | Dari bottom sheet tekan **Detail** atau **Rute**, lalu ganti mode `Jalan Kaki` ↔ `Kendaraan`. | Detail fasilitas, jarak, estimasi waktu, dan polyline rute tampil di peta mini tanpa error. | Belum dijalankan | | |
| AND-05 | Login, Daftar, & Mode Tamu | Buka halaman **Masuk/Daftar**: uji **Lanjut Tanpa Masuk**, **Daftar Akun** (tanpa pilih peran -> selalu `warga`), dan **Masuk** dengan akun `warga` serta `validator`. | Mode tamu hanya bisa baca (saat tekan `Usulkan Titik` diarahkan ke `/auth`); daftar menghasilkan peran `warga`; login menyimpan token di `flutter_secure_storage`. | Belum dijalankan | | |
| AND-06 | Form Tambah Titik (5 Langkah) | Login sebagai `warga`, buka **Usulkan Titik**, jalankan langkah 1–5 (pin peta, nama/kapasitas, fasilitas, foto, kirim). | Semua langkah berjalan mulus; status awal ditampilkan sebagai `Usulan Komunitas (Menunggu Verifikasi)`; setelah kirim kembali ke Peta. | Belum dijalankan | | |
| AND-07 | Kamera, Galeri, & Validasi Foto | Pada Langkah 4 Tambah Titik, uji: (a) pilih foto JPG/PNG < 5 MB dari galeri, (b) ambil foto via kamera, (c) pilih file non-JPG/PNG atau > 5 MB. | Foto valid diterima dan diunggah (`POST /points/{id}/photos`); file tidak valid ditolak dengan pesan klien yang jelas (dan server tetap memvalidasi ulang). | Belum dijalankan | | |
| AND-08 | Laporan Kondisi Titik | Pada Detail Titik, tekan **Lapor Kondisi Titik**, pilih jenis kondisi + catatan, lalu kirim. | Laporan terkirim (`POST /points/{id}/reports`); bila melebihi batas laju (429) muncul pesan Indonesia yang jelas. | Belum dijalankan | | |
| AND-09 | Panel Validator (6 Butir & Scope) | Login sebagai `warga` -> buka `/validator` (harus diarahkan ke pengajuan validator). Login sebagai `validator` -> cek cakupan wilayah, isi checklist 6 butir, uji **Setujui** (konfirmasi + toast), **Tolak** (alasan wajib), tab **Laporan**, dan tab **Audit**. | Role guard berjalan; persetujuan/penolakan memperbarui antrean & audit; titik di luar wilayah menghasilkan pesan `403 OUT_OF_REGION_SCOPE` yang jelas. | Belum dijalankan | | |
| AND-10 | Checklist Kesiapsiagaan | Buka tab **Checklist**, pindah tab `Erupsi`, `Gempa & Tsunami`, `Longsor`, aktifkan filter kelompok rentan, centang beberapa item, lalu tutup & buka ulang aplikasi. | Sumber kelompok tampil, status MAGMA tampil verbatim, progres centang tetap tersimpan setelah aplikasi dibuka ulang. | Belum dijalankan | | |
| AND-11 | Posko (Logistik & Piket) | Buka tab **Posko**, tambah/ubah item logistik dan tambah/hapus jadwal piket. | Data tersimpan via `PUT /posko/{id}/logistics` dan `PUT /posko/{id}/shifts`, tampil ulang setelah muat ulang. | Belum dijalankan | | |
| AND-12 | Ketahanan Offline & Token Kedaluwarsa | Aktifkan mode pesawat lalu muat ulang Beranda/Peta/Detail; uji juga sesi dengan token kedaluwarsa (401). | Aplikasi tidak crash; menampilkan cache luring dengan penanda kesegaran atau pesan offline/401 yang jelas. | Belum dijalankan | | |
| AND-13 | Aksesibilitas (Skala Teks 1.3x) | Ubah ukuran font sistem Android ke 130% (Large), lalu cek semua tab utama & halaman Tentang (termasuk tombol lisensi Flutter). | Tidak ada teks terpotong/overflow, label bottom nav terbaca jelas, semua tombol mudah disentuh (min 48dp). | Belum dijalankan | | |

---

## B. Uji Manual pada Web (Chrome / Edge Desktop & Mobile Viewport)

Prasyarat uji:
- Jalankan `flutter run -d chrome --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=<URL_BACKEND>` atau buka hasil deploy Web (`deploy-web.yml`).

| ID | Area | Langkah Pengujian | Hasil yang Diharapkan | Hasil (`Pass`/`Fail`/`Blocked`) | Penguji & Tanggal | Catatan |
|---|---|---|---|---|---|---|
| WEB-01 | Layout Desktop (`>= 840dp`) | Buka di viewport desktop (`1280x800`), periksa `NavigationRail` kiri, Beranda (Web-01), Peta split view (Web-02), dan Validator split view (Web-03). | Sidebar tampil rapi, Peta & Validator menampilkan panel daftar di kiri dan peta/detail di kanan tanpa overflow. | Belum dijalankan | | |
| WEB-02 | Peta OSM & Rute di Browser | Buka Peta, geser/zoom, filter marker, klik marker, buka Detail & Rute (`foot`/`car`). | Tile OSM tampil dengan atribusi `© OpenStreetMap contributors`, polyline rute tampil jelas. | Belum dijalankan | | |
| WEB-03 | Login, Tambah Titik, & Upload Foto Web | Login, buat usulan titik baru, unggah file JPG/PNG dari file picker browser. | Multipart upload berhasil (`MultipartFile.fromBytes`), tidak ada error `dart:io` di web. | Belum dijalankan | | |
| WEB-04 | Panel Validator, Checklist, Posko | Uji persetujuan/penolakan 6 butir di Web-03, progres checklist tersimpan di `localStorage`, dan edit logistik/piket di Posko. | Semua fungsi berjalan konsisten seperti di Android. | Belum dijalankan | | |
| WEB-05 | Halaman Tentang & Lisensi Flutter | Buka **Tentang & Atribusi**, periksa daftar lisensi `COMPONENTS.md`, lalu klik **Lihat Semua Lisensi Paket Flutter**. | Halaman lisensi bawaan Flutter terbuka dan menampilkan lisensi seluruh paket tanpa error. | Belum dijalankan | | |
| WEB-06 | Ketahanan Jaringan (DevTools Offline / 429) | Di Chrome DevTools aktifkan `Network -> Offline`, lalu muat ulang halaman/tab. | Muncul pesan error jaringan Indonesia atau cache luring tanpa crash / blank screen. | Belum dijalankan | | |
