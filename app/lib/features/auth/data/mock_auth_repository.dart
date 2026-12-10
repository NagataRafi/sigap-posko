import '../../../core/network/api_error.dart';
import '../../../core/network/token_storage.dart';
import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';

/// Implementasi mock autentikasi selaras kontrak v2 (`USE_MOCK=true`).
class MockAuthRepository implements AuthRepository {
  MockAuthRepository(this._tokenStorage);

  final TokenStorage _tokenStorage;
  UserProfile? _currentUser;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty || password.isEmpty) {
      throw const ApiException(
        code: 'INVALID_CREDENTIALS',
        message: 'Email dan kata sandi wajib diisi.',
        statusCode: 401,
      );
    }

    final UserProfile user;
    if (normalized.contains('admin')) {
      user = UserProfile(
        id: '11111111-1111-4111-8111-111111111103',
        email: normalized,
        fullName: 'Admin Posko (Demo)',
        role: UserRole.admin,
      );
    } else if (normalized.contains('validator')) {
      user = UserProfile(
        id: '11111111-1111-4111-8111-111111111102',
        email: normalized,
        fullName: 'Relawan Validator Sleman (Demo)',
        role: UserRole.validator,
        scopes: const <ValidatorScopeItem>[
          ValidatorScopeItem(
            regionCode: '34.04',
            regionName: 'Kabupaten Sleman, DI Yogyakarta',
          ),
        ],
      );
    } else {
      user = UserProfile(
        id: '11111111-1111-4111-8111-111111111101',
        email: normalized,
        fullName: 'Warga Pakem (Demo)',
        role: UserRole.warga,
      );
    }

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
  }) async {
    final user = UserProfile(
      id: '11111111-1111-4111-8111-111111111199',
      email: email.trim().toLowerCase(),
      fullName: fullName.trim(),
      role: UserRole.warga,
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
  Future<ValidatorRequest> submitValidatorRequest({
    required String regionCode,
    required String regionName,
    required String organization,
    required String documentProofUrl,
    String? notes,
  }) async {
    final user = _currentUser;
    if (user == null) {
      throw const ApiException(
        code: 'UNAUTHORIZED',
        message: 'Silakan masuk terlebih dahulu.',
        statusCode: 401,
      );
    }
    if (user.role != UserRole.warga) {
      throw const ApiException(
        code: 'FORBIDDEN',
        message: 'Pengajuan validator hanya untuk akun Warga.',
        statusCode: 403,
      );
    }

    return ValidatorRequest(
      id: '55555555-5555-4555-8555-555555555501',
      userId: user.id,
      regionCode: regionCode.trim(),
      regionName: regionName.trim(),
      organization: organization.trim(),
      documentProofUrl: documentProofUrl.trim(),
      notes: notes?.trim(),
      status: ValidatorRequestStatus.pending,
      createdAt: DateTime.now().toUtc(),
    );
  }

  @override
  Future<void> logout() async {
    _currentUser = null;
    await _tokenStorage.clearAccessToken();
  }
}
