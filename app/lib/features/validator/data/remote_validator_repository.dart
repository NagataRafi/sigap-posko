import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/point_status_tokens.dart';
import '../../points/domain/assembly_point.dart';
import '../domain/validator_models.dart';
import '../domain/validator_repository.dart';

/// Implementasi remote (`dio`) menuju `/api/v1/validator/*` (kontrak v2).
class RemoteValidatorRepository implements ValidatorRepository {
  const RemoteValidatorRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<AssemblyPoint>> fetchQueue() async {
    try {
      final response =
          await _dio.get<Map<String, dynamic>>('/validator/queue');
      final items = (response.data?['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>();
      return items.map((json) {
        final coords =
            json['coordinates'] as Map<String, dynamic>? ?? const {};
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
          description: json['description'] as String?,
          regionCode: json['region_code'] as String?,
          regionName: json['region_name'] as String?,
        );
      }).toList();
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }

  @override
  Future<List<ValidationLogEntry>> fetchAuditLog() async {
    try {
      final response =
          await _dio.get<Map<String, dynamic>>('/validator/audit');
      final items = (response.data?['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>();
      return items.map((json) {
        final rawSnap = json['checklist_snapshot'] as Map<String, dynamic>?;
        return ValidationLogEntry(
          id: json['id'] as String? ?? '',
          pointId: json['point_id'] as String? ?? '',
          action: json['action'] as String? ?? '',
          previousStatus: json['previous_status'] as String? ?? '',
          newStatus: json['new_status'] as String? ?? '',
          createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
              DateTime.now().toUtc(),
          reason: json['reason'] as String?,
          checklistSnapshot: rawSnap?.map(
            (k, v) => MapEntry(k, v == true),
          ),
        );
      }).toList();
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }

  @override
  Future<List<PointReport>> fetchReports({String? status}) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/validator/reports',
        queryParameters: <String, dynamic>{
          if (status != null && status.isNotEmpty) 'status': status,
        },
      );
      final items = (response.data?['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>();
      return items.map((json) {
        final rawType = json['type'] as String? ?? 'other';
        final type = PointReportType.values.firstWhere(
          (t) => t.apiValue == rawType,
          orElse: () => PointReportType.other,
        );
        return PointReport(
          id: json['id'] as String? ?? '',
          pointId: json['point_id'] as String? ?? '',
          type: type,
          status: json['status'] as String? ?? 'open',
          createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
              DateTime.now().toUtc(),
          note: json['note'] as String?,
          photo: json['photo'] as String?,
        );
      }).toList();
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }

  @override
  Future<void> approvePoint(
    String pointId, {
    required ValidatorApprovalChecklist checklist,
    String? notes,
  }) async {
    try {
      await _dio.post<void>(
        '/validator/points/$pointId/approve',
        data: <String, dynamic>{
          'checklist': checklist.toJson(),
          'notes': ?notes,
        },
      );
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }

  @override
  Future<void> rejectPoint(String pointId, {required String reason}) async {
    try {
      await _dio.post<void>(
        '/validator/points/$pointId/reject',
        data: <String, dynamic>{'reason': reason},
      );
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }
}
