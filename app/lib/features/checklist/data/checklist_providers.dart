import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../domain/checklist_repository.dart';
import 'mock_checklist_repository.dart';
import 'remote_checklist_repository.dart';

final checklistRepositoryProvider = Provider<ChecklistRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.useMock) {
    return const MockChecklistRepository();
  }
  return RemoteChecklistRepository(ref.watch(dioProvider));
});
