import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/offline_home_cache.dart';
import '../domain/assembly_point.dart';
import '../domain/points_repository.dart';
import 'mock_points_repository.dart';
import 'remote_points_repository.dart';

final pointsRepositoryProvider = Provider<PointsRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.useMock) {
    return MockPointsRepository();
  }
  return RemotePointsRepository(
    ref.watch(dioProvider),
    ref.watch(offlineHomeCacheProvider),
  );
});

final assemblyPointsProvider =
    FutureProvider<AssemblyPointListResult>((ref) async {
  final repo = ref.watch(pointsRepositoryProvider);
  final cache = ref.watch(offlineHomeCacheProvider);
  final result = await repo.listPoints();
  if (!result.isFromCache) {
    await cache.savePoints(result);
  }
  return result;
});

final pointDetailProvider =
    FutureProvider.family<AssemblyPoint?, String>((ref, pointId) async {
  final repo = ref.watch(pointsRepositoryProvider);
  final cache = ref.watch(offlineHomeCacheProvider);
  final point = await repo.getPointDetail(pointId);
  if (point != null && !point.isFromCache) {
    await cache.savePointDetail(point);
  }
  return point;
});

typedef RouteRequestKey = ({
  String pointId,
  double fromLat,
  double fromLng,
  double toLat,
  double toLng,
  String mode,
});

final evacuationRouteProvider =
    FutureProvider.family<EvacuationRoute, RouteRequestKey>((ref, key) async {
  try {
    return await ref.watch(pointsRepositoryProvider).getRoute(
          fromLat: key.fromLat,
          fromLng: key.fromLng,
          toPointId: key.pointId,
          mode: key.mode,
        );
  } catch (error) {
    final apiError = ApiException.fromError(error);
    return EvacuationRoute.straightLineFallback(
      toPointId: key.pointId,
      fromLat: key.fromLat,
      fromLng: key.fromLng,
      toLat: key.toLat,
      toLng: key.toLng,
      mode: key.mode,
      reason: apiError.userFriendlyMessage,
    );
  }
});
