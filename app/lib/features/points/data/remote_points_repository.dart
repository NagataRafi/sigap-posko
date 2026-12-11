import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart';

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
      final point = _parsePoint(data);
      await _offlineCache?.savePointDetail(point);
      return point;
    } catch (error) {
      final apiErr = ApiException.fromError(error);
      if (apiErr.code == 'NETWORK_ERROR' || apiErr.code == 'TIMEOUT') {
        final cached = await _offlineCache?.readPointDetail(id);
        if (cached != null) return cached;
      }
      throw apiErr;
    }
  }

  @override
  Future<AssemblyPoint> createPoint({
    required String name,
    required String category,
    required int capacity,
    required bool hasWater,
    required bool hasSanitation,
    required bool isDisabilityAccessible,
    required double lat,
    required double lng,
    String? address,
    String? description,
    String? regionCode,
    String? regionName,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/points',
        data: <String, dynamic>{
          'name': name,
          if (description != null && description.isNotEmpty)
            'description': description,
          'category': category,
          'capacity': capacity,
          'has_water': hasWater,
          'has_sanitation': hasSanitation,
          'is_disability_accessible': isDisabilityAccessible,
          if (address != null && address.isNotEmpty) 'address': address,
          if (regionCode != null && regionCode.isNotEmpty)
            'region_code': regionCode,
          if (regionName != null && regionName.isNotEmpty)
            'region_name': regionName,
          'coordinates': <String, double>{'lat': lat, 'lng': lng},
        },
      );
      return _parsePoint(response.data ?? const <String, dynamic>{});
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }

  @override
  Future<PointPhoto> uploadPointPhoto(
    String pointId, {
    required Uint8List bytes,
    required String filename,
  }) async {
    try {
      final formData = FormData.fromMap(<String, dynamic>{
        'file': MultipartFile.fromBytes(bytes, filename: filename),
      });
      final response = await _dio.post<Map<String, dynamic>>(
        '/points/$pointId/photos',
        data: formData,
      );
      final data = response.data ?? const <String, dynamic>{};
      return PointPhoto(
        id: data['id'] as String? ?? '',
        pointId: data['point_id'] as String? ?? pointId,
        contentType: data['content_type'] as String? ?? 'image/jpeg',
        url: data['url'] as String? ?? '',
      );
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }

  @override
  Future<PointReport> createReport(
    String pointId, {
    required PointReportType type,
    String? note,
    String? photo,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/points/$pointId/reports',
        data: <String, dynamic>{
          'type': type.apiValue,
          if (note != null && note.isNotEmpty) 'note': note,
          if (photo != null && photo.isNotEmpty) 'photo': photo,
        },
      );
      final data = response.data ?? const <String, dynamic>{};
      return PointReport(
        id: data['id'] as String? ?? '',
        pointId: data['point_id'] as String? ?? pointId,
        type: type,
        status: data['status'] as String? ?? 'open',
        note: data['note'] as String?,
        photo: data['photo'] as String?,
        createdAt: DateTime.tryParse(data['created_at'] as String? ?? '') ??
            DateTime.now().toUtc(),
      );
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
      final geometry = data['geometry'] as Map<String, dynamic>? ?? const {};
      final rawCoords =
          geometry['coordinates'] as List<dynamic>? ?? const <dynamic>[];
      final points = rawCoords
          .whereType<List<dynamic>>()
          .where((pair) => pair.length >= 2)
          .map(
            (pair) => LatLng(
              (pair[1] as num).toDouble(),
              (pair[0] as num).toDouble(),
            ),
          )
          .toList();

      return EvacuationRoute(
        toPointId: data['to_point_id'] as String? ?? toPointId,
        mode: data['mode'] as String? ?? mode,
        distanceMeters: (data['distance_meters'] as num?)?.toDouble() ?? 0,
        durationSeconds: (data['duration_seconds'] as num?)?.toDouble() ?? 0,
        attribution:
            data['attribution'] as String? ?? ComplianceConstants.osmAttribution,
        cached: data['cached'] as bool? ?? false,
        provider: data['provider'] as String? ?? 'osrm',
        isSample: false,
        isStraightLineFallback: false,
        geometryPoints: points,
      );
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }

  AssemblyPoint _parsePoint(Map<String, dynamic> json) {
    final coords = json['coordinates'] as Map<String, dynamic>? ?? const {};
    final rawStatus = json['status'] as String?;
    final rawPhotos = (json['photos'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(
          (ph) => PointPhoto(
            id: ph['id'] as String? ?? '',
            pointId: ph['point_id'] as String? ?? '',
            contentType: ph['content_type'] as String? ?? 'image/jpeg',
            url: ph['url'] as String? ?? '',
          ),
        )
        .toList();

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
      description: json['description'] as String?,
      regionCode: json['region_code'] as String?,
      regionName: json['region_name'] as String?,
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      photos: rawPhotos,
      fetchedAt: DateTime.now().toUtc(),
      isFromCache: false,
      clientFreshness: DataFreshness.fresh,
    );
  }

  StatusCapacitySummary _parseSummary(Map<String, dynamic>? json) {
    return StatusCapacitySummary(
      count: (json?['count'] as num?)?.toInt() ?? 0,
      totalCapacity: (json?['total_capacity'] as num?)?.toInt() ?? 0,
    );
  }
}
