import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../../../core/network/token_storage.dart';
import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';

/// Implementasi remote (`dio`) menuju `/api/v1/auth/*` sesuai kontrak API v2.
class RemoteAuthRepository implements AuthRepository {
  const RemoteAuthRepository(this._dio, this._tokenStorage);

  final Dio _dio;
  final TokenStorage _tokenStorage;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: <String, dynamic>{'email': email, 'password': password},
      );
      final session =
          _parseSession(response.data ?? const <String, dynamic>{});
      await _tokenStorage.writeAccessToken(session.accessToken);
      return session;
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }

  @override
  Future<AuthSession> register({
    required String email,
    required String password,
    required String fullName,
  }) async {
    try {
      // Kontrak v2: registrasi publik tidak menerima field `role` (selalu warga).
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/register',
        data: <String, dynamic>{
          'email': email,
          'password': password,
          'full_name': fullName,
        },
      );
      final session =
          _parseSession(response.data ?? const <String, dynamic>{});
      await _tokenStorage.writeAccessToken(session.accessToken);
      return session;
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }

  @override
  Future<UserProfile?> getCurrentUser() async {
    final token = await _tokenStorage.readAccessToken();
    if (token == null || token.isEmpty) return null;
    try {
      final response = await _dio.get<Map<String, dynamic>>('/auth/me');
      final data = response.data;
      if (data == null) return null;
      return _parseUser(data);
    } catch (error) {
      final apiErr = ApiException.fromError(error);
      if (apiErr.statusCode == 401) {
        await _tokenStorage.clearAccessToken();
        return null;
      }
      throw apiErr;
    }
  }

  @override
  Future<ValidatorRequest> submitValidatorRequest({
    required String regionCode,
    required String regionName,
    required String organization,
    required String documentProofUrl,
    String? notes,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/validator-requests',
        data: <String, dynamic>{
          'region_code': regionCode,
          'region_name': regionName,
          'organization': organization,
          'document_proof_url': documentProofUrl,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        },
      );
      return _parseValidatorRequest(
        response.data ?? const <String, dynamic>{},
      );
    } catch (error) {
      throw ApiException.fromError(error);
    }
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
    final rawScopes = (json['scopes'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(
          (s) => ValidatorScopeItem(
            regionCode: s['region_code'] as String? ?? '',
            regionName: s['region_name'] as String? ?? '',
          ),
        )
        .toList();

    return UserProfile(
      id: json['id'] as String? ?? '',
      email: json['email'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      role: role,
      isActive: json['is_active'] as bool? ?? true,
      scopes: rawScopes,
    );
  }

  ValidatorRequest _parseValidatorRequest(Map<String, dynamic> json) {
    final status = switch (json['status'] as String?) {
      'approved' => ValidatorRequestStatus.approved,
      'rejected' => ValidatorRequestStatus.rejected,
      _ => ValidatorRequestStatus.pending,
    };
    return ValidatorRequest(
      id: json['id'] as String? ?? '',
      userId: json['user_id'] as String? ?? '',
      regionCode: json['region_code'] as String? ?? '',
      regionName: json['region_name'] as String? ?? '',
      organization: json['organization'] as String? ?? '',
      documentProofUrl: json['document_proof_url'] as String? ?? '',
      notes: json['notes'] as String?,
      status: status,
      rejectionReason: json['rejection_reason'] as String?,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}
