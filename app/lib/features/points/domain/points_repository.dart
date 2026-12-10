import 'dart:typed_data';

import '../../../core/theme/point_status_tokens.dart';
import 'assembly_point.dart';

/// Kontrak repositori titik kumpul evakuasi, unggah foto, rute, dan laporan kondisi.
abstract interface class PointsRepository {
  Future<AssemblyPointListResult> listPoints({
    double? lat,
    double? lng,
    double radiusKm = 10,
    AssemblyPointStatus? status,
    bool accessibleOnly = false,
  });

  Future<AssemblyPoint?> getPointDetail(String id);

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
  });

  Future<PointPhoto> uploadPointPhoto(
    String pointId, {
    required Uint8List bytes,
    required String filename,
  });

  Future<PointReport> createReport(
    String pointId, {
    required PointReportType type,
    String? note,
    String? photo,
  });

  Future<EvacuationRoute> getRoute({
    required double fromLat,
    required double fromLng,
    required String toPointId,
    String mode = 'foot',
  });
}
