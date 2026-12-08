import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/token_storage.dart';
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
