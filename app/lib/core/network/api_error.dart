import 'package:dio/dio.dart';

/// Representasi galat API sesuai format seragam backend:
/// `{"error": {"code": "...", "message": "..."}}`.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
  });

  final String code;
  final String message;
  final int? statusCode;

  /// Pesan galat berbahasa Indonesia yang jelas untuk pengguna.
  String get userFriendlyMessage {
    switch (statusCode) {
      case 401:
        if (code == 'INVALID_CREDENTIALS') {
          return 'Email atau kata sandi tidak valid. Periksa kembali lalu coba lagi.';
        }
        return 'Sesi masuk Anda diperlukan atau telah berakhir. Silakan masuk kembali.';
      case 403:
        if (code == 'OUT_OF_REGION_SCOPE') {
          return 'Akses ditolak: titik ini berada di luar cakupan wilayah validator Anda.';
        }
        return 'Akses ditolak: akun Anda tidak memiliki izin untuk aksi ini.';
      case 422:
        return message.isNotEmpty
            ? 'Data tidak valid: $message'
            : 'Data yang dikirim belum lengkap atau tidak sesuai format.';
      case 429:
        return 'Terlalu banyak permintaan dalam waktu singkat. Mohon tunggu sebentar sebelum mencoba lagi.';
      default:
        if (code == 'NETWORK_ERROR') {
          return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
        }
        if (code == 'TIMEOUT') {
          return 'Koneksi ke server melebihi batas waktu. Coba muat ulang beberapa saat lagi.';
        }
        return message.isNotEmpty
            ? message
            : 'Terjadi kendala saat menghubungi layanan.';
    }
  }

  /// Mengubah galat `DioException` (atau objek galat lain) menjadi [ApiException].
  static ApiException fromError(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      if (error.error is ApiException) {
        return error.error! as ApiException;
      }
      final status = error.response?.statusCode;
      final data = error.response?.data;
      if (data is Map<String, dynamic> && data['error'] is Map<String, dynamic>) {
        final err = data['error'] as Map<String, dynamic>;
        return ApiException(
          code: err['code'] as String? ?? 'HTTP_${status ?? 0}',
          message: err['message'] as String? ?? 'Permintaan gagal diproses.',
          statusCode: status,
        );
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        return const ApiException(
          code: 'TIMEOUT',
          message: 'Koneksi ke server melebihi batas waktu.',
        );
      }
      if (error.type == DioExceptionType.connectionError) {
        return const ApiException(
          code: 'NETWORK_ERROR',
          message: 'Tidak dapat terhubung ke server.',
        );
      }
      return ApiException(
        code: status != null ? 'HTTP_$status' : 'NETWORK_ERROR',
        message: error.message ?? 'Terjadi kesalahan jaringan.',
        statusCode: status,
      );
    }
    return ApiException(
      code: 'UNKNOWN_ERROR',
      message: error.toString(),
    );
  }

  @override
  String toString() => 'ApiException($code, status=$statusCode): $message';
}
