import 'dart:typed_data';

import 'package:latlong2/latlong.dart';

import '../../../core/compliance/compliance_constants.dart';
import '../../../core/compliance/freshness_badge.dart';
import '../../../core/theme/point_status_tokens.dart';
import '../domain/assembly_point.dart';
import '../domain/points_repository.dart';

/// Implementasi mock repositori titik kumpul (`USE_MOCK=true`).
class MockPointsRepository implements PointsRepository {
  MockPointsRepository();

  final List<AssemblyPoint> _points = <AssemblyPoint>[
    const AssemblyPoint(
      id: '22222222-2222-4222-8222-222222222201',
      name: 'Balai Desa Pakembinangun',
      status: AssemblyPointStatus.verified,
      category: 'balai_desa',
      capacity: 350,
      hasWater: true,
      hasSanitation: true,
      isDisabilityAccessible: true,
      lat: -7.665,
      lng: 110.42,
      address: 'Jl. Kaliurang KM 17, Pakembinangun, Pakem, Sleman',
      description:
          'Pendopo balai desa dengan sumber air bersih, MCK terpisah, dan jalur landai.',
      regionCode: '34.04',
      regionName: 'Kabupaten Sleman, DI Yogyakarta',
      distanceKm: 0.8,
    ),
    const AssemblyPoint(
      id: '22222222-2222-4222-8222-222222222202',
      name: 'Lapangan SMPN 2 Pakem',
      status: AssemblyPointStatus.community,
      category: 'lapangan',
      capacity: 200,
      hasWater: true,
      hasSanitation: false,
      isDisabilityAccessible: false,
      lat: -7.6695,
      lng: 110.4175,
      address: 'Pakembinangun, Pakem, Sleman',
      description: 'Usulan komunitas warga untuk titik kumpul terbuka sementara.',
      regionCode: '34.04',
      regionName: 'Kabupaten Sleman, DI Yogyakarta',
      distanceKm: 1.2,
    ),
  ];

  @override
  Future<AssemblyPointListResult> listPoints({
    double? lat,
    double? lng,
    double radiusKm = 10,
    AssemblyPointStatus? status,
    bool accessibleOnly = false,
  }) async {
    final items = _points.where((p) {
      if (status != null && p.status != status) return false;
      if (accessibleOnly && !p.isDisabilityAccessible) return false;
      return true;
    }).toList();

    final communityItems =
        items.where((p) => p.status == AssemblyPointStatus.community).toList();
    final verifiedItems =
        items.where((p) => p.status == AssemblyPointStatus.verified).toList();

    return AssemblyPointListResult(
      items: items,
      communitySummary: StatusCapacitySummary(
        count: communityItems.length,
        totalCapacity: communityItems.fold(0, (sum, p) => sum + p.capacity),
      ),
      verifiedSummary: StatusCapacitySummary(
        count: verifiedItems.length,
        totalCapacity: verifiedItems.fold(0, (sum, p) => sum + p.capacity),
      ),
      fetchedAt: DateTime.now().toUtc(),
      isFromCache: false,
      clientFreshness: DataFreshness.fresh,
    );
  }

  @override
  Future<AssemblyPoint?> getPointDetail(String id) async {
    for (final point in _points) {
      if (point.id == id) return point;
    }
    return _points.first;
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
    final created = AssemblyPoint(
      id: 'pt-mock-${_points.length + 1}',
      name: name,
      status: AssemblyPointStatus.community,
      category: category,
      capacity: capacity,
      hasWater: hasWater,
      hasSanitation: hasSanitation,
      isDisabilityAccessible: isDisabilityAccessible,
      lat: lat,
      lng: lng,
      address: address,
      description: description,
      regionCode: regionCode ?? '34.04',
      regionName: regionName ?? 'Kabupaten Sleman, DI Yogyakarta',
      distanceKm: 0.5,
      fetchedAt: DateTime.now().toUtc(),
    );
    _points.insert(0, created);
    return created;
  }

  @override
  Future<PointPhoto> uploadPointPhoto(
    String pointId, {
    required Uint8List bytes,
    required String filename,
  }) async {
    return PointPhoto(
      id: 'photo-mock-1',
      pointId: pointId,
      contentType: filename.toLowerCase().endsWith('.png')
          ? 'image/png'
          : 'image/jpeg',
      url: '/uploads/$pointId/$filename',
    );
  }

  @override
  Future<PointReport> createReport(
    String pointId, {
    required PointReportType type,
    String? note,
    String? photo,
  }) async {
    return PointReport(
      id: 'rep-mock-1',
      pointId: pointId,
      type: type,
      status: 'open',
      note: note,
      photo: photo,
      createdAt: DateTime.now().toUtc(),
    );
  }

  @override
  Future<EvacuationRoute> getRoute({
    required double fromLat,
    required double fromLng,
    required String toPointId,
    String mode = 'foot',
  }) async {
    final target = await getPointDetail(toPointId);
    final toLat = target?.lat ?? -7.665;
    final toLng = target?.lng ?? 110.42;
    final midLat = (fromLat + toLat) / 2 + 0.0012;
    final midLng = (fromLng + toLng) / 2 - 0.001;

    return EvacuationRoute(
      toPointId: toPointId,
      mode: mode,
      distanceMeters: mode == 'car' ? 1450 : 1200,
      durationSeconds: mode == 'car' ? 240 : 900,
      attribution: ComplianceConstants.osmAttribution,
      cached: true,
      provider: 'mock',
      isSample: true,
      isStraightLineFallback: false,
      geometryPoints: <LatLng>[
        LatLng(fromLat, fromLng),
        LatLng(midLat, midLng),
        LatLng(toLat, toLng),
      ],
    );
  }
}
