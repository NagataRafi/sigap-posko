import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Konfigurasi runtime aplikasi dari `--dart-define`.
///
/// Kredensial MAGMA tidak pernah disimpan di klien; semua panggilan ke MAGMA
/// hanya melalui server backend SIGAP-Posko.
class AppConfig {
  const AppConfig({
    required this.useMock,
    required this.apiBaseUrl,
  });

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

  factory AppConfig.fromEnvironment() {
    return const AppConfig(
      useMock: envUseMock,
      apiBaseUrl: envApiBaseUrl,
    );
  }

  final bool useMock;
  final String apiBaseUrl;
}

final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});
