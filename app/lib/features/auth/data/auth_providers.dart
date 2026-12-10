import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/token_storage.dart';
import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';
import 'mock_auth_repository.dart';
import 'remote_auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  final tokenStorage = ref.watch(tokenStorageProvider);
  if (config.useMock) {
    return MockAuthRepository(tokenStorage);
  }
  return RemoteAuthRepository(ref.watch(dioProvider), tokenStorage);
});

enum AuthSessionStatus { unauthenticated, guestReadOnly, authenticated }

class AuthSessionState {
  const AuthSessionState({
    required this.status,
    this.user,
    this.latestValidatorRequest,
  });

  const AuthSessionState.unauthenticated()
      : status = AuthSessionStatus.unauthenticated,
        user = null,
        latestValidatorRequest = null;

  const AuthSessionState.guestReadOnly()
      : status = AuthSessionStatus.guestReadOnly,
        user = null,
        latestValidatorRequest = null;

  const AuthSessionState.authenticated(
    UserProfile this.user, {
    this.latestValidatorRequest,
  }) : status = AuthSessionStatus.authenticated;

  final AuthSessionStatus status;
  final UserProfile? user;
  final ValidatorRequest? latestValidatorRequest;

  bool get isAuthenticated =>
      status == AuthSessionStatus.authenticated && user != null;
  bool get isGuestReadOnly => status == AuthSessionStatus.guestReadOnly;

  /// Tambah titik & laporan kondisi wajib login.
  bool get canSubmitCommunityData => isAuthenticated;
}

class AuthSessionController extends Notifier<AuthSessionState> {
  @override
  AuthSessionState build() => const AuthSessionState.unauthenticated();

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  Future<void> restoreSession() async {
    final profile = await _repo.getCurrentUser();
    if (profile != null) {
      state = AuthSessionState.authenticated(profile);
    }
  }

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final session = await _repo.login(email: email, password: password);
    state = AuthSessionState.authenticated(session.user);
    return session;
  }

  Future<AuthSession> register({
    required String email,
    required String password,
    required String fullName,
  }) async {
    final session = await _repo.register(
      email: email,
      password: password,
      fullName: fullName,
    );
    state = AuthSessionState.authenticated(session.user);
    return session;
  }

  void continueWithoutLogin() {
    state = const AuthSessionState.guestReadOnly();
  }

  Future<ValidatorRequest> submitValidatorRequest({
    required String regionCode,
    required String regionName,
    required String organization,
    required String documentProofUrl,
    String? notes,
  }) async {
    final req = await _repo.submitValidatorRequest(
      regionCode: regionCode,
      regionName: regionName,
      organization: organization,
      documentProofUrl: documentProofUrl,
      notes: notes,
    );
    if (state.user != null) {
      state = AuthSessionState.authenticated(
        state.user!,
        latestValidatorRequest: req,
      );
    }
    return req;
  }

  Future<void> logout() async {
    await _repo.logout();
    state = const AuthSessionState.unauthenticated();
  }
}

final authSessionProvider =
    NotifierProvider<AuthSessionController, AuthSessionState>(
  AuthSessionController.new,
);
