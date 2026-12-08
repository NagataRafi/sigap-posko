import '../../../core/theme/point_status_tokens.dart';
import 'assembly_point.dart';

/// Kontrak repositori titik kumpul evakuasi dan proksi rute.
abstract interface class PointsRepository {
  Future<AssemblyPointListResult> listPoints({
    double? lat,
    double? lng,
    double radiusKm = 10,
    AssemblyPointStatus? status,
    bool accessibleOnly = false,
  });

  Future<AssemblyPoint?> getPointDetail(String id);

  Future<EvacuationRoute> getRoute({
    required double fromLat,
    required double fromLng,
    required String toPointId,
    String mode = 'foot',
  });
}
