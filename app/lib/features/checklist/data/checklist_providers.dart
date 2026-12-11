import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/dio_client.dart';
import '../domain/checklist_models.dart';
import '../domain/checklist_repository.dart';
import 'mock_checklist_repository.dart';
import 'remote_checklist_repository.dart';

const _checkedIdsPrefsKey = 'checklist_checked_item_ids_v1';

final checklistRepositoryProvider = Provider<ChecklistRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.useMock) {
    return const MockChecklistRepository();
  }
  return RemoteChecklistRepository(ref.watch(dioProvider));
});

final checklistGroupsProvider =
    FutureProvider.family<List<ChecklistGroup>, String>((ref, hazard) {
  return ref.watch(checklistRepositoryProvider).fetchChecklists(hazard: hazard);
});

/// Menyimpan ID item checklist yang dicentang secara lokal di `shared_preferences`.
class ChecklistProgressController extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_checkedIdsPrefsKey) ?? const <String>[];
    return saved.toSet();
  }

  Future<void> toggle(String itemId) async {
    final current = Set<String>.from(state.value ?? const <String>{});
    if (current.contains(itemId)) {
      current.remove(itemId);
    } else {
      current.add(itemId);
    }
    state = AsyncData(current);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_checkedIdsPrefsKey, current.toList()..sort());
  }

  Future<void> resetForIds(Iterable<String> itemIds) async {
    final current = Set<String>.from(state.value ?? const <String>{});
    current.removeAll(itemIds);
    state = AsyncData(current);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_checkedIdsPrefsKey, current.toList()..sort());
  }
}

final checklistProgressProvider =
    AsyncNotifierProvider<ChecklistProgressController, Set<String>>(
  ChecklistProgressController.new,
);
