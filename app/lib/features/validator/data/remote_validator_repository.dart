import 'package:dio/dio.dart';

import '../../../core/theme/point_status_tokens.dart';
import '../../points/domain/assembly_point.dart';
import '../domain/validator_models.dart';
import '../domain/validator_repository.dart';

/// Implementasi remote (stub `dio`) menuju `/api/v1/validator/*`.
class RemoteValidatorRepository implements ValidatorRepository {
  const RemoteValidatorRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<AssemblyPoint>> fetchQueue() async {
    final response = await _dio.get<Map<String, dynamic>>('/validator/queue');
    final items = (response.data?['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    return items.map((json) {
      final coords = json['coordinates'] as Map<String, dynamic>? ?? const {};
      return AssemblyPoint(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        status: AssemblyPointStatus.community,
        category: json['category'] as String? ?? 'lainnya',
        capacity: (json['capacity'] as num?)?.toInt() ?? 0,
        hasWater: json['has_water'] as bool? ?? false,
        hasSanitation: json['has_sanitation'] as bool? ?? false,
        isDisabilityAccessible:
            json['is_disability_accessible'] as bool? ?? false,
        lat: (coords['lat'] as num?)?.toDouble() ?? 0,
        lng: (coords['lng'] as num?)?.toDouble() ?? 0,
        address: json['address'] as String?,
      );
    }).toList();
  }

  @override
  Future<List<ValidationLogEntry>> fetchAuditLog() async {
    final response = await _dio.get<Map<String, dynamic>>('/validator/audit');
    final items = (response.data?['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    return items
        .map(
          (json) => ValidationLogEntry(
            id: json['id'] as String? ?? '',
            pointId: json['point_id'] as String? ?? '',
            action: json['action'] as String? ?? '',
            previousStatus: json['previous_status'] as String? ?? '',
            newStatus: json['new_status'] as String? ?? '',
            createdAt:
                DateTime.tryParse(json['created_at'] as String? ?? '') ??
                    DateTime.now().toUtc(),
            reason: json['reason'] as String?,
          ),
        )
        .toList();
  }

  @override
  Future<void> approvePoint(String pointId, {String? notes}) async {
    await _dio.post<void>(
      '/validator/points/$pointId/approve',
      data: <String, dynamic>{'notes': ?notes},
    );
  }

  @override
  Future<void> rejectPoint(String pointId, {required String reason}) async {
    await _dio.post<void>(
      '/validator/points/$pointId/reject',
      data: <String, dynamic>{'reason': reason},
    );
  }
}
