import '../../../core/compliance/compliance_constants.dart';
import '../../../core/theme/point_status_tokens.dart';
import '../domain/assembly_point.dart';
import '../domain/points_repository.dart';

/// Implementasi mock repositori titik kumpul (`USE_MOCK=true`).
class MockPointsRepository implements PointsRepository {
  const MockPointsRepository();

  static const List<AssemblyPoint> _samplePoints = <AssemblyPoint>[
    AssemblyPoint(
      id: 'pt-001',
      name: 'Balai Desa Hargobinangun',
      status: AssemblyPointStatus.verified,
      category: 'balai_desa',
      capacity: 350,
      hasWater: true,
      hasSanitation: true,
      isDisabilityAccessible: true,
      lat: -7.6032,
      lng: 110.4221,
      address: 'Jl. Kaliurang KM 20, Pakem, Sleman',
      distanceKm: 1.2,
    ),
    AssemblyPoint(
      id: 'pt-002',
      name: 'Lapangan SMPN 2 Pakem',
      status: AssemblyPointStatus.community,
      category: 'sekolah',
      capacity: 200,
      hasWater: true,
      hasSanitation: false,
      isDisabilityAccessible: false,
      lat: -7.6588,
      lng: 110.4184,
      address: 'Pakembinangun, Pakem, Sleman',
      distanceKm: 2.4,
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
    final items = _samplePoints.where((p) {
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
    );
  }

  @override
  Future<AssemblyPoint?> getPointDetail(String id) async {
    for (final point in _samplePoints) {
      if (point.id == id) return point;
    }
    return _samplePoints.first;
  }

  @override
  Future<EvacuationRoute> getRoute({
    required double fromLat,
    required double fromLng,
    required String toPointId,
    String mode = 'foot',
  }) async {
    return EvacuationRoute(
      toPointId: toPointId,
      mode: mode,
      distanceMeters: 1200,
      durationSeconds: 900,
      attribution: ComplianceConstants.osmAttribution,
      cached: true,
    );
  }
}
