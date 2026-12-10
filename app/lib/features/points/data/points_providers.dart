import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/offline_home_cache.dart';
import '../domain/assembly_point.dart';
import '../domain/points_repository.dart';
import 'mock_points_repository.dart';
import 'remote_points_repository.dart';

final pointsRepositoryProvider = Provider<PointsRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.useMock) {
    return const MockPointsRepository();
  }
  return RemotePointsRepository(
    ref.watch(dioProvider),
    ref.watch(offlineHomeCacheProvider),
  );
});

final assemblyPointsProvider = FutureProvider<AssemblyPointListResult>((ref) async {
  final repo = ref.watch(pointsRepositoryProvider);
  final cache = ref.watch(offlineHomeCacheProvider);
  final result = await repo.listPoints();
  if (!result.isFromCache) {
    await cache.savePoints(result);
  }
  return result;
});
