import 'package:dio/dio.dart';

import '../../../core/compliance/compliance_constants.dart';
import '../../../core/theme/point_status_tokens.dart';
import '../domain/assembly_point.dart';
import '../domain/points_repository.dart';

/// Implementasi remote (stub `dio`) menuju `/api/v1/points` dan `/api/v1/route`.
class RemotePointsRepository implements PointsRepository {
  const RemotePointsRepository(this._dio);

  final Dio _dio;

  @override
  Future<AssemblyPointListResult> listPoints({
    double? lat,
    double? lng,
    double radiusKm = 10,
    AssemblyPointStatus? status,
    bool accessibleOnly = false,
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/points',
      queryParameters: <String, dynamic>{
        'lat': ?lat,
        'lng': ?lng,
        'radius_km': radiusKm,
        if (status != null)
          'status': status == AssemblyPointStatus.verified
              ? 'verified_volunteer'
              : 'community',
        'accessible_only': accessibleOnly,
      },
    );

    final data = response.data ?? const <String, dynamic>{};
    final items = (data['items'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(_parsePoint)
        .toList();
    final summary =
        data['summary_by_status'] as Map<String, dynamic>? ?? const {};

    return AssemblyPointListResult(
      items: items,
      communitySummary: _parseSummary(
        summary['community'] as Map<String, dynamic>?,
      ),
      verifiedSummary: _parseSummary(
        summary['verified_volunteer'] as Map<String, dynamic>?,
      ),
    );
  }

  @override
  Future<AssemblyPoint?> getPointDetail(String id) async {
    final response = await _dio.get<Map<String, dynamic>>('/points/$id');
    final data = response.data;
    if (data == null) return null;
    return _parsePoint(data);
  }

  @override
  Future<EvacuationRoute> getRoute({
    required double fromLat,
    required double fromLng,
    required String toPointId,
    String mode = 'foot',
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/route',
      queryParameters: <String, dynamic>{
        'from_lat': fromLat,
        'from_lng': fromLng,
        'to_point_id': toPointId,
        'mode': mode,
      },
    );

    final data = response.data ?? const <String, dynamic>{};
    return EvacuationRoute(
      toPointId: data['to_point_id'] as String? ?? toPointId,
      mode: data['mode'] as String? ?? mode,
      distanceMeters: (data['distance_meters'] as num?)?.toDouble() ?? 0,
      durationSeconds: (data['duration_seconds'] as num?)?.toDouble() ?? 0,
      attribution:
          data['attribution'] as String? ?? ComplianceConstants.osmAttribution,
      cached: data['cached'] as bool? ?? false,
    );
  }

  AssemblyPoint _parsePoint(Map<String, dynamic> json) {
    final coords = json['coordinates'] as Map<String, dynamic>? ?? const {};
    final rawStatus = json['status'] as String?;
    return AssemblyPoint(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      status: rawStatus == 'verified_volunteer'
          ? AssemblyPointStatus.verified
          : AssemblyPointStatus.community,
      category: json['category'] as String? ?? 'lainnya',
      capacity: (json['capacity'] as num?)?.toInt() ?? 0,
      hasWater: json['has_water'] as bool? ?? false,
      hasSanitation: json['has_sanitation'] as bool? ?? false,
      isDisabilityAccessible:
          json['is_disability_accessible'] as bool? ?? false,
      lat: (coords['lat'] as num?)?.toDouble() ?? 0,
      lng: (coords['lng'] as num?)?.toDouble() ?? 0,
      address: json['address'] as String?,
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
    );
  }

  StatusCapacitySummary _parseSummary(Map<String, dynamic>? json) {
    return StatusCapacitySummary(
      count: (json?['count'] as num?)?.toInt() ?? 0,
      totalCapacity: (json?['total_capacity'] as num?)?.toInt() ?? 0,
    );
  }
}
