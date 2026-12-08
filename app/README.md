# SIGAP-Posko Flutter App (`app/`)

Aplikasi lintas platform Flutter (`android`, `ios`, `web`) untuk **SIGAP-Posko**.

## Versi SDK Terpin (Lokal & CI)

- **Flutter:** `3.47.9` (channel `stable`)
- **Dart:** `3.13.7`
- **Desain UI:** `package:material_ui/material_ui.dart` (`material_ui ^1.13.0`, kompatibel Flutter 3.47+ dan 3.50+)

Versi Flutter di atas disamakan dengan konfigurasi GitHub Actions pada `.github/workflows/app-ci.yml`.

## Menjalankan & Memverifikasi

```bash
cd app
flutter pub get
flutter analyze --fatal-infos
flutter test

# Jalankan dengan data mock (default) di Chrome
flutter run -d chrome --dart-define=USE_MOCK=true

# Jalankan terhadap backend lokal
flutter run -d chrome --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=http://localhost:8000/api/v1
```
