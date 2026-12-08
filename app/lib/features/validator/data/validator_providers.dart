import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../domain/validator_repository.dart';
import 'mock_validator_repository.dart';
import 'remote_validator_repository.dart';

final validatorRepositoryProvider = Provider<ValidatorRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.useMock) {
    return const MockValidatorRepository();
  }
  return RemoteValidatorRepository(ref.watch(dioProvider));
});
