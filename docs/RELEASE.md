# Panduan Rilis & Distribusi — SIGAP-Posko

Dokumen ini menjelaskan pipeline rilis lintas platform (`Android`, `Web`, `iOS`) dan pemindaian kerentanan dependensi (`OSV-Scanner`) di GitHub Actions.

---

## 1. Rilis Android APK (Tag `v*` + Keystore di GitHub Secrets)

Workflow: [`.github/workflows/release-android.yml`](../.github/workflows/release-android.yml)

### A. Membuat Keystore Rilis (Sekali Saja)

> [!CAUTION]
> **SIMPAN CADANGAN KEYSTORE & KATA SANDI DI TEMPAT AMAN (OFFLINE / PASSWORD MANAGER)!**
> Berkas `.jks`/`.keystore` dan kata sandinya **TIDAK BOLEH** dimasukkan ke repository Git.
> Jika keystore hilang atau lupa kata sandi, aplikasi Android tidak dapat diperbarui (*update*) dengan `applicationId` yang sama (`org.sigapposko.sigap_posko`) dan pengguna harus mencopot pemasangan versi lama terlebih dahulu.

Jalankan perintah `keytool` (dari JDK 17+) di komputer lokal Anda:

```bash
keytool -genkeypair -v \
  -keystore sigap-posko-upload.jks \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -alias sigap_posko_release
```

Setelah selesai:
1. Simpan berkas `sigap-posko-upload.jks` beserta `storePassword`, `keyAlias`, dan `keyPassword` pada **minimal dua media cadangan aman** (mis. password manager terenkripsi + penyimpanan offline).
2. Konversi berkas keystore ke Base64 satu baris untuk GitHub Secrets:
   - **Windows PowerShell:**
     ```powershell
     [Convert]::ToBase64String([IO.File]::ReadAllBytes("sigap-posko-upload.jks")) | Set-Clipboard
     ```
   - **Linux / macOS:**
     ```bash
     base64 -w 0 sigap-posko-upload.jks   # Linux
     base64 -i sigap-posko-upload.jks | tr -d '\n'   # macOS
     ```

### B. Mengisi GitHub Secrets & Variables

Buka **GitHub Repository → Settings → Secrets and variables → Actions**:

**Secrets (Wajib):**
| Nama Secret | Isi |
| :--- | :--- |
| `ANDROID_KEYSTORE_BASE64` | Hasil encode Base64 dari `sigap-posko-upload.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | Kata sandi keystore (`storePassword`) |
| `ANDROID_KEY_ALIAS` | Alias kunci (mis. `sigap_posko_release`) |
| `ANDROID_KEY_PASSWORD` | Kata sandi alias kunci (`keyPassword`) |

**Variables (Opsional):**
- `RELEASE_USE_MOCK`: `true` (default) atau `false` jika sudah terhubung ke backend produksi.
- `API_BASE_URL`: URL HTTPS backend `/api/v1` (mis. `https://api.sigap-posko.org/api/v1`).

### C. Memicu Rilis APK

```bash
git tag v0.1.0
git push origin v0.1.0
```

Workflow akan menjalankan `flutter analyze --fatal-infos` dan `flutter test` (Flutter `3.47.9`), menandatangani APK rilis, membersihkan berkas keystore sementara, lalu melampirkan `sigap-posko-v0.1.0.apk` beserta berkas checksum `.sha256` ke **GitHub Releases**.

---

## 2. Build & Deploy Web (`flutter build web`)

Workflow: [`.github/workflows/deploy-web.yml`](../.github/workflows/deploy-web.yml)

### Status GitHub Pages pada Repository Ini

Repository `NagataRafi/sigap-posko` saat ini berstatus **private** (`visibility: PRIVATE`) dan GitHub Pages belum aktif (`404 Not Found`). Pada paket **GitHub Free**, **GitHub Pages hanya tersedia untuk repository public** (repository private memerlukan **GitHub Pro / Team / Enterprise**).

Oleh karena itu, workflow ini menyiapkan **Cloudflare Pages** sebagai target utama (default) sekaligus mendukung **GitHub Pages** bila status repo/paket berubah:

| Target | `--base-href` | Syarat |
| :--- | :--- | :--- |
| **Cloudflare Pages** *(default)* | `/` | Set Secrets `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`, serta Variables `ENABLE_CLOUDFLARE_PAGES=true` dan `CLOUDFLARE_PAGES_PROJECT` (default: `sigap-posko`). Routing SPA `go_router` didukung oleh [`app/web/_redirects`](../app/web/_redirects). |
| **GitHub Pages** | `/sigap-posko/` | Repo diubah menjadi **public** atau menggunakan **GitHub Pro/Team**, aktifkan **Settings → Pages → Source: GitHub Actions**, dan set Variable `WEB_DEPLOY_TARGET=github_pages`. |
| **Artifact Only** | `/` | Tanpa secret apa pun, hasil build tetap tersimpan sebagai artefak `sigap-posko-web-dist` di tab Actions. |

---

## 3. Build iOS Tanpa Tanda Tangan (Manual — `workflow_dispatch`)

Workflow: [`.github/workflows/build-ios-unsigned.yml`](../.github/workflows/build-ios-unsigned.yml)

> [!WARNING]
> **Kuota Menit Runner macOS Terbatas!**
> Pada repository **private** GitHub, runner `macOS` memakai pengali **10×** terhadap kuota menit gratis (2.000 menit Linux/bulan setara maksimal ~200 menit macOS/bulan). Oleh karena itu, workflow ini **TIDAK dijalankan otomatis** pada push/PR/tag dan hanya dipicu manual lewat tab **Actions → Build iOS Unsigned IPA (Manual) → Run workflow**.

### Batasan Sideload (`AltStore` / `Sideloadly`)

Artefak `sigap-posko-unsigned.ipa` dibuat dengan `flutter build ios --release --no-codesign` dan belum ditandatangani oleh Apple Developer Certificate. Untuk memasangnya di perangkat iOS fisik menggunakan **AltStore** atau **Sideloadly**:
- Diperlukan komputer perantara + Apple ID untuk menandatangani ulang (*re-sign*) saat proses instalasi.
- **Masa berlaku 7 hari (Apple ID gratis):** Sertifikat penandatanganan gratis kedaluwarsa setiap **7 hari**, sehingga aplikasi wajib di-*refresh*/ditandatangani ulang setiap minggu (atau bertahan 1 tahun jika menggunakan akun Apple Developer berbayar).
- **Batas 3 aplikasi aktif:** Akun Apple ID gratis dibatasi maksimal 3 aplikasi sideload aktif secara bersamaan di satu perangkat.
- **Developer Mode:** Pada iOS 16+, pengguna wajib mengaktifkan **Settings → Privacy & Security → Developer Mode**.

---

## 4. Pemindaian Kerentanan Dependensi (`OSV-Scanner`)

Workflow [`.github/workflows/app-ci.yml`](../.github/workflows/app-ci.yml) menyertakan job `osv-scan` yang memindai `app/pubspec.lock` menggunakan `google/osv-scanner-action/osv-scanner-action@v2.7.1` pada setiap push/PR ke `main` yang menyentuh `app/`.

Laporan hasil pemindaian disimpan sebagai artefak GitHub Actions bernama **`osv-pubspec-lock-report`** (`osv-report.json`, retensi 30 hari).
