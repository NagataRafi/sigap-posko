import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../domain/posko_models.dart';
import '../domain/posko_repository.dart';
import 'mock_posko_repository.dart';
import 'remote_posko_repository.dart';

const kDefaultPoskoId = '22222222-2222-4222-8222-222222222201';

final poskoRepositoryProvider = Provider<PoskoRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.useMock) {
    return MockPoskoRepository();
  }
  return RemotePoskoRepository(ref.watch(dioProvider));
});

final poskoLogisticsProvider =
    FutureProvider.family<List<PoskoLogisticItem>, String>((ref, poskoId) {
  return ref.watch(poskoRepositoryProvider).fetchLogistics(poskoId);
});

final poskoShiftsProvider =
    FutureProvider.family<List<PoskoShiftItem>, String>((ref, poskoId) {
  return ref.watch(poskoRepositoryProvider).fetchShifts(poskoId);
});
