import 'auth_models.dart';

/// Kontrak repositori autentikasi pengguna (token disimpan lewat `flutter_secure_storage`).
abstract interface class AuthRepository {
  Future<AuthSession> login({
    required String email,
    required String password,
  });

  Future<AuthSession> register({
    required String email,
    required String password,
    required String fullName,
    UserRole role = UserRole.warga,
  });

  Future<UserProfile?> getCurrentUser();

  Future<void> logout();
}
