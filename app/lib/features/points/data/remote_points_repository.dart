import 'package:dio/dio.dart';

import '../../../core/compliance/compliance_constants.dart';
import '../../../core/compliance/freshness_badge.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/offline_home_cache.dart';
import '../../../core/theme/point_status_tokens.dart';
import '../domain/assembly_point.dart';
import '../domain/points_repository.dart';

/// Implementasi remote (`dio`) menuju `/api/v1/points` dan `/api/v1/route`
/// dengan fallback ke [OfflineHomeCache] saat jaringan luring/timeout.
class RemotePointsRepository implements PointsRepository {
  const RemotePointsRepository(this._dio, [this._offlineCache]);

  final Dio _dio;
  final OfflineHomeCache? _offlineCache;

  @override
  Future<AssemblyPointListResult> listPoints({
    double? lat,
    double? lng,
    double radiusKm = 10,
    AssemblyPointStatus? status,
    bool accessibleOnly = false,
  }) async {
    try {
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
      final fetchedAt = DateTime.now().toUtc();

      final result = AssemblyPointListResult(
        items: items,
        communitySummary: _parseSummary(
          summary['community'] as Map<String, dynamic>?,
        ),
        verifiedSummary: _parseSummary(
          summary['verified_volunteer'] as Map<String, dynamic>?,
        ),
        fetchedAt: fetchedAt,
        isFromCache: false,
        clientFreshness: DataFreshness.fresh,
      );

      if (status == null && !accessibleOnly) {
        await _offlineCache?.savePoints(result);
      }

      return result;
    } catch (error) {
      final apiErr = ApiException.fromError(error);
      if (apiErr.code == 'NETWORK_ERROR' || apiErr.code == 'TIMEOUT') {
        final cached = await _offlineCache?.readPoints();
        if (cached != null) return cached;
      }
      throw apiErr;
    }
  }

  @override
  Future<AssemblyPoint?> getPointDetail(String id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/points/$id');
      final data = response.data;
      if (data == null) return null;
      return _parsePoint(data);
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }

  @override
  Future<EvacuationRoute> getRoute({
    required double fromLat,
    required double fromLng,
    required String toPointId,
    String mode = 'foot',
  }) async {
    try {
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
    } catch (error) {
      throw ApiException.fromError(error);
    }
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
      regionCode: json['region_code'] as String?,
      regionName: json['region_name'] as String?,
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
