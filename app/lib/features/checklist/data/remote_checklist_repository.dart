import 'package:dio/dio.dart';

import '../domain/checklist_models.dart';
import '../domain/checklist_repository.dart';

/// Implementasi remote (stub `dio`) menuju `GET /api/v1/checklists`.
class RemoteChecklistRepository implements ChecklistRepository {
  const RemoteChecklistRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<ChecklistGroup>> fetchChecklists({
    String? hazard,
    String? level,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/checklists',
      queryParameters: <String, dynamic>{
        if (hazard != null && hazard.isNotEmpty) 'hazard': hazard,
        if (level != null && level.isNotEmpty) 'level': level,
      },
    );

    final data = response.data ?? const <String, dynamic>{};
    final groups = (data['groups'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>();

    return groups.map((g) {
      final rawItems = (g['items'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>();
      return ChecklistGroup(
        hazard: g['hazard'] as String? ?? '',
        level: g['level'] as String? ?? '',
        title: g['title'] as String? ?? '',
        source: g['source'] as String?,
        items: rawItems
            .map(
              (item) => ChecklistItem(
                id: item['id'] as String? ?? '',
                label: item['label'] as String? ?? '',
                priority: item['priority'] as String? ?? 'wajib',
                vulnerableTags:
                    (item['vulnerable_tags'] as List<dynamic>? ?? const [])
                        .map((e) => e.toString())
                        .toList(),
              ),
            )
            .toList(),
      );
    }).toList();
  }
}
