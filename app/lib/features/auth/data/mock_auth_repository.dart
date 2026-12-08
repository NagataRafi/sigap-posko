import '../../../core/network/token_storage.dart';
import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';

/// Implementasi mock autentikasi (`USE_MOCK=true`).
class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this._tokenStorage);

  final TokenStorage _tokenStorage;
  UserProfile? _currentUser;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final user = UserProfile(
      id: 'mock-user-01',
      email: email,
      fullName: 'Relawan Contoh',
      role: email.contains('validator') ? UserRole.validator : UserRole.warga,
    );
    const token = 'mock-session-token';
    await _tokenStorage.writeAccessToken(token);
    _currentUser = user;
    return AuthSession(accessToken: token, user: user);
  }

  @override
  Future<AuthSession> register({
    required String email,
    required String password,
    required String fullName,
    UserRole role = UserRole.warga,
  }) async {
    final user = UserProfile(
      id: 'mock-user-02',
      email: email,
      fullName: fullName,
      role: role,
    );
    const token = 'mock-session-token';
    await _tokenStorage.writeAccessToken(token);
    _currentUser = user;
    return AuthSession(accessToken: token, user: user);
  }

  @override
  Future<UserProfile?> getCurrentUser() async {
    final token = await _tokenStorage.readAccessToken();
    if (token == null || token.isEmpty) return null;
    return _currentUser;
  }

  @override
  Future<void> logout() async {
    _currentUser = null;
    await _tokenStorage.clearAccessToken();
  }
}
