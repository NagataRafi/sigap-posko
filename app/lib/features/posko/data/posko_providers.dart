import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../domain/posko_repository.dart';
import 'mock_posko_repository.dart';
import 'remote_posko_repository.dart';

final poskoRepositoryProvider = Provider<PoskoRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.useMock) {
    return const MockPoskoRepository();
  }
  return RemotePoskoRepository(ref.watch(dioProvider));
});
