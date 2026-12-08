import 'package:dio/dio.dart';

import '../../../core/network/token_storage.dart';
import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';

/// Implementasi remote (stub `dio`) menuju `/api/v1/auth/*`.
class RemoteAuthRepository implements AuthRepository {
  const RemoteAuthRepository(this._dio, this._tokenStorage);

  final Dio _dio;
  final TokenStorage _tokenStorage;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/auth/login',
      data: <String, dynamic>{'email': email, 'password': password},
    );
    final session = _parseSession(response.data ?? const <String, dynamic>{});
    await _tokenStorage.writeAccessToken(session.accessToken);
    return session;
  }

  @override
  Future<AuthSession> register({
    required String email,
    required String password,
    required String fullName,
    UserRole role = UserRole.warga,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/auth/register',
      data: <String, dynamic>{
        'email': email,
        'password': password,
        'full_name': fullName,
        'role': role.name,
      },
    );
    final session = _parseSession(response.data ?? const <String, dynamic>{});
    await _tokenStorage.writeAccessToken(session.accessToken);
    return session;
  }

  @override
  Future<UserProfile?> getCurrentUser() async {
    final token = await _tokenStorage.readAccessToken();
    if (token == null || token.isEmpty) return null;
    final response = await _dio.get<Map<String, dynamic>>('/auth/me');
    final data = response.data;
    if (data == null) return null;
    return _parseUser(data);
  }

  @override
  Future<void> logout() => _tokenStorage.clearAccessToken();

  AuthSession _parseSession(Map<String, dynamic> json) {
    final userJson = json['user'] as Map<String, dynamic>? ?? const {};
    return AuthSession(
      accessToken: json['access_token'] as String? ?? '',
      user: _parseUser(userJson),
    );
  }

  UserProfile _parseUser(Map<String, dynamic> json) {
    final role = switch (json['role'] as String?) {
      'validator' => UserRole.validator,
      'admin' => UserRole.admin,
      _ => UserRole.warga,
    };
    return UserProfile(
      id: json['id'] as String? ?? '',
      email: json['email'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      role: role,
    );
  }
}
