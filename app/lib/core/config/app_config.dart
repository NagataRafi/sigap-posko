import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Konfigurasi runtime aplikasi dari `--dart-define`.
///
/// Kredensial MAGMA tidak pernah disimpan di klien; semua panggilan data MAGMA
/// maupun proksi WMS opsional dikonfigurasi tanpa menyimpan rahasia di klien.
class AppConfig {
  const AppConfig({
    required this.useMock,
    required this.apiBaseUrl,
    this.wmsBaseUrl = defaultWmsBaseUrl,
  });

  static const String defaultWmsBaseUrl =
      'https://vsi.esdm.go.id/data/api/public/geohazard/map-layer/wms';

  /// Mengaktifkan repositori mock (data contoh) jika `true`.
  static const bool envUseMock = bool.fromEnvironment(
    'USE_MOCK',
    defaultValue: true,
  );

  /// URL dasar API backend SIGAP-Posko (prefiks `/api/v1`).
  static const String envApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000/api/v1',
  );

  /// URL endpoint WMS bahaya geologi (dapat diarahkan ke proksi server untuk Web/CORS).
  static const String envWmsBaseUrl = String.fromEnvironment(
    'WMS_BASE_URL',
    defaultValue: defaultWmsBaseUrl,
  );

  factory AppConfig.fromEnvironment() {
    return const AppConfig(
      useMock: envUseMock,
      apiBaseUrl: envApiBaseUrl,
      wmsBaseUrl: envWmsBaseUrl,
    );
  }

  final bool useMock;
  final String apiBaseUrl;
  final String wmsBaseUrl;

  /// `WMSTileLayerOptions` pada `flutter_map` menambahkan `&service=WMS...` langsung
  /// setelah `baseUrl`, sehingga `?` wajib dipastikan ada agar query valid.
  String get wmsQueryBaseUrl {
    final trimmed = wmsBaseUrl.trim();
    final base = trimmed.isEmpty ? defaultWmsBaseUrl : trimmed;
    if (base.contains('?')) return base;
    return '$base?';
  }
}

final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});
