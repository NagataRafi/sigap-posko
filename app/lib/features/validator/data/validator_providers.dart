import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../../points/domain/assembly_point.dart';
import '../domain/validator_models.dart';
import '../domain/validator_repository.dart';
import 'mock_validator_repository.dart';
import 'remote_validator_repository.dart';

final validatorRepositoryProvider = Provider<ValidatorRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.useMock) {
    return MockValidatorRepository();
  }
  return RemoteValidatorRepository(ref.watch(dioProvider));
});

final validatorQueueProvider = FutureProvider<List<AssemblyPoint>>((ref) {
  return ref.watch(validatorRepositoryProvider).fetchQueue();
});

final validatorAuditProvider = FutureProvider<List<ValidationLogEntry>>((ref) {
  return ref.watch(validatorRepositoryProvider).fetchAuditLog();
});

final validatorReportsProvider =
    FutureProvider.family<List<PointReport>, String?>((ref, status) {
  return ref.watch(validatorRepositoryProvider).fetchReports(status: status);
});
