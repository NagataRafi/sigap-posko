import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../domain/assembly_point.dart';
import '../domain/points_repository.dart';
import 'mock_points_repository.dart';
import 'remote_points_repository.dart';

final pointsRepositoryProvider = Provider<PointsRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.useMock) {
    return const MockPointsRepository();
  }
  return RemotePointsRepository(ref.watch(dioProvider));
});

final assemblyPointsProvider = FutureProvider<AssemblyPointListResult>((ref) {
  return ref.watch(pointsRepositoryProvider).listPoints();
});
