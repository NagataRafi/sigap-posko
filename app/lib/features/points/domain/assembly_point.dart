import 'package:latlong2/latlong.dart';

import '../../../core/compliance/freshness_badge.dart';
import '../../../core/theme/point_status_tokens.dart';

class PointPhoto {
  const PointPhoto({
    required this.id,
    required this.pointId,
    required this.contentType,
    required this.url,
  });

  final String id;
  final String pointId;
  final String contentType;
  final String url;
}

/// Ringkasan atau detail titik kumpul evakuasi.
class AssemblyPoint {
  const AssemblyPoint({
    required this.id,
    required this.name,
    required this.status,
    required this.category,
    required this.capacity,
    required this.hasWater,
    required this.hasSanitation,
    required this.isDisabilityAccessible,
    required this.lat,
    required this.lng,
    this.address,
    this.description,
    this.regionCode,
    this.regionName,
    this.distanceKm,
    this.photos = const <PointPhoto>[],
    this.fetchedAt,
    this.isFromCache = false,
    this.clientFreshness = DataFreshness.fresh,
  });

  final String id;
  final String name;
  final AssemblyPointStatus status;
  final String category;
  final int capacity;
  final bool hasWater;
  final bool hasSanitation;
  final bool isDisabilityAccessible;
  final double lat;
  final double lng;
  final String? address;
  final String? description;
  final String? regionCode;
  final String? regionName;
  final double? distanceKm;
  final List<PointPhoto> photos;
  final DateTime? fetchedAt;
  final bool isFromCache;
  final DataFreshness clientFreshness;
}

class StatusCapacitySummary {
  const StatusCapacitySummary({
    required this.count,
    required this.totalCapacity,
  });

  final int count;
  final int totalCapacity;
}

/// Hasil daftar titik kumpul dengan pemisahan kapasitas `community` vs `verified`.
class AssemblyPointListResult {
  const AssemblyPointListResult({
    required this.items,
    required this.communitySummary,
    required this.verifiedSummary,
    this.fetchedAt,
    this.isFromCache = false,
    this.clientFreshness = DataFreshness.fresh,
  });

  final List<AssemblyPoint> items;
  final StatusCapacitySummary communitySummary;
  final StatusCapacitySummary verifiedSummary;
  final DateTime? fetchedAt;
  final bool isFromCache;
  final DataFreshness clientFreshness;
}

class EvacuationRoute {
  const EvacuationRoute({
    required this.toPointId,
    required this.mode,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.attribution,
    required this.cached,
    this.geometryPoints = const <LatLng>[],
  });

  final String toPointId;
  final String mode;
  final double distanceMeters;
  final double durationSeconds;
  final String attribution;
  final bool cached;
  final List<LatLng> geometryPoints;
}

enum PointReportType {
  signFaded('sign_faded', 'Rambu / papan petunjuk pudar'),
  routeBlocked('route_blocked', 'Jalur evakuasi tertutup'),
  capacityChanged('capacity_changed', 'Kapasitas titik berubah'),
  other('other', 'Kondisi lainnya');

  const PointReportType(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

class PointReport {
  const PointReport({
    required this.id,
    required this.pointId,
    required this.type,
    required this.status,
    required this.createdAt,
    this.note,
    this.photo,
  });

  final String id;
  final String pointId;
  final PointReportType type;
  final String status;
  final DateTime createdAt;
  final String? note;
  final String? photo;
}
