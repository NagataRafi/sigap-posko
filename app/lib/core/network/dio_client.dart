import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import 'api_error.dart';
import 'token_storage.dart';

/// Klien HTTP `Dio` menuju backend SIGAP-Posko (`API_BASE_URL`).
///
/// Menyisipkan header `Authorization: Bearer <token>` dari `TokenStorage`
/// bila pengguna sudah masuk, dan memetakan payload galat seragam
/// `{"error": {"code", "message"}}` ke [ApiException].
/// Tidak pernah menyimpan rahasia MAGMA di klien.
Dio createDioClient({
  required AppConfig config,
  required TokenStorage tokenStorage,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: const <String, String>{
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await tokenStorage.readAccessToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) {
        final apiErr = ApiException.fromError(error);
        handler.next(
          error.copyWith(
            error: apiErr,
            message: apiErr.userFriendlyMessage,
          ),
        );
      },
    ),
  );

  return dio;
}

final dioProvider = Provider<Dio>((ref) {
  final config = ref.watch(appConfigProvider);
  final tokenStorage = ref.watch(tokenStorageProvider);
  return createDioClient(config: config, tokenStorage: tokenStorage);
});
