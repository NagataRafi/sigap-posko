/// Daftar rute aplikasi sesuai layar desain `01`–`13` dan layar Web (`Web-01`–`Web-03`).
abstract final class AppRoutes {
  // 4 tab utama Bottom Navigation (Mobile) & Sidebar (Web)
  static const String beranda = '/'; // 01-Beranda / Web-01-Beranda
  static const String map = '/map'; // 02-Peta-Evakuasi / Web-02-Peta-Evakuasi
  static const String checklist = '/checklist'; // 05-Checklist-Kesiapsiagaan
  static const String posko = '/posko'; // 08-Posko

  // Layar fitur lanjutan
  static const String pointNew = '/points/new'; // 04-Tambah-Titik-Kumpul
  static const String pointDetail = '/points/:id'; // 03-Detail-Titik-Rute
  static String pointDetailPath(String id) => '/points/$id';
  static const String auth = '/auth'; // 06-Login-Daftar
  static const String validator = '/validator'; // 07-Validator / Web-03-Validator
  static const String about = '/about'; // 09-Tentang-Atribusi

  // Layar state wajib (10–13)
  static const String stateLoading = '/states/loading'; // 10-State-Loading
  static const String stateEmpty = '/states/empty'; // 11-State-Kosong
  static const String stateError = '/states/error'; // 12-State-Error
  static const String stateOffline =
      '/states/offline'; // 13-State-Offline-Cache-Kedaluwarsa

  // Alias eksplisit untuk 3 layar Web desktop
  static const String webBeranda = '/web/beranda'; // Web-01-Beranda
  static const String webMap = '/web/peta'; // Web-02-Peta-Evakuasi
  static const String webValidator = '/web/validator'; // Web-03-Validator
}
