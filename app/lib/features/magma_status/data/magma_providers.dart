import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/offline_home_cache.dart';
import '../domain/magma_repository.dart';
import '../domain/magma_status_item.dart';
import 'mock_magma_repository.dart';
import 'remote_magma_repository.dart';

final magmaRepositoryProvider = Provider<MagmaRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.useMock) {
    return const MockMagmaRepository();
  }
  return RemoteMagmaRepository(
    ref.watch(dioProvider),
    ref.watch(offlineHomeCacheProvider),
  );
});

final magmaStatusFeedProvider = FutureProvider<MagmaStatusFeed>((ref) async {
  final repo = ref.watch(magmaRepositoryProvider);
  final cache = ref.watch(offlineHomeCacheProvider);
  final feed = await repo.fetchStatuses();
  if (!feed.isFromCache) {
    await cache.saveMagmaFeed(feed);
  }
  return feed;
});
