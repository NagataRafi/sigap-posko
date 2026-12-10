import 'auth_models.dart';

/// Kontrak repositori autentikasi pengguna sesuai kontrak API v2
/// (token disimpan lewat `flutter_secure_storage`).
abstract interface class AuthRepository {
  Future<AuthSession> login({
    required String email,
    required String password,
  });

  /// Registrasi publik selalu membuat peran `warga` (tanpa parameter `role`).
  Future<AuthSession> register({
    required String email,
    required String password,
    required String fullName,
  });

  Future<UserProfile?> getCurrentUser();

  Future<ValidatorRequest> submitValidatorRequest({
    required String regionCode,
    required String regionName,
    required String organization,
    required String documentProofUrl,
    String? notes,
  });

  Future<void> logout();
}
