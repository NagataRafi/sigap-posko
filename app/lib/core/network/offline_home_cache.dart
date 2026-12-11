import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/magma_status/domain/magma_status_item.dart';
import '../../features/points/domain/assembly_point.dart';
import '../compliance/compliance_constants.dart';
import '../compliance/freshness_badge.dart';
import '../theme/point_status_tokens.dart';
import 'local_cache.dart';

/// Menghitung status kesegaran data secara deterministik di sisi klien
/// berdasarkan selisih waktu [fetchedAt] terhadap [now].
///
/// Aturan kepatuhan: data > 24 jam selalu berstatus `stale` (**Kedaluwarsa**)
/// dan tidak boleh ditampilkan sebagai data terkini.
DataFreshness computeClientFreshness(
  DateTime fetchedAt, {
  DateTime? now,
}) {
  final reference = (now ?? DateTime.now()).toUtc();
  final age = reference.difference(fetchedAt.toUtc());
  if (age > const Duration(hours: 24)) {
    return DataFreshness.stale;
  }
  if (age > const Duration(minutes: 15)) {
    return DataFreshness.cache;
  }
  return DataFreshness.fresh;
}

/// Cache luring ringkasan MAGMA dan titik kumpul terdekat berbasis `shared_preferences`.
class OfflineHomeCache {
  const OfflineHomeCache(this._localCache);

  static const String _magmaKey = 'offline_magma_feed_v1';
  static const String _pointsKey = 'offline_nearest_points_v1';
  static const String _pointDetailPrefix = 'offline_point_detail_v1_';

  final LocalCache _localCache;

  Future<void> saveMagmaFeed(MagmaStatusFeed feed) async {
    final payload = <String, dynamic>{
      'mode': feed.mode,
      'disclaimer': feed.disclaimer,
      'fetched_at': feed.fetchedAt.toUtc().toIso8601String(),
      'items': feed.items
          .map(
            (item) => <String, dynamic>{
              'id': item.id,
              'source': item.source,
              'issued_at': item.issuedAt.toUtc().toIso8601String(),
              'fetched_at': item.fetchedAt.toUtc().toIso8601String(),
              'freshness': item.freshness.name,
              'raw_text': item.rawText,
              'name': item.name,
              'hazard_type': item.hazardType,
              'region': item.region,
              'lat': item.lat,
              'lng': item.lng,
              'is_sample': item.isSample,
              'sample_label': item.sampleLabel,
            },
          )
          .toList(),
    };
    await _localCache.writeString(_magmaKey, jsonEncode(payload));
  }

  Future<MagmaStatusFeed?> readMagmaFeed({DateTime? now}) async {
    final raw = await _localCache.readString(_magmaKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final fetchedAt =
          DateTime.tryParse(map['fetched_at'] as String? ?? '') ??
              (await _localCache.readSavedAt(_magmaKey)) ??
              DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
      final clientFreshness = computeClientFreshness(fetchedAt, now: now);
      // Saat dibaca dari cache luring, jangan pernah menandai sebagai 'Terbaru'.
      final offlineFreshness = clientFreshness == DataFreshness.fresh
          ? DataFreshness.cache
          : clientFreshness;

      final items = (map['items'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map((item) {
        final itemFetchedAt =
            DateTime.tryParse(item['fetched_at'] as String? ?? '') ?? fetchedAt;
        final itemClientFreshness =
            computeClientFreshness(itemFetchedAt, now: now);
        final effectiveFreshness = itemClientFreshness == DataFreshness.fresh
            ? DataFreshness.cache
            : itemClientFreshness;

        return MagmaStatusItem(
          id: item['id'] as String? ?? '',
          source:
              item['source'] as String? ?? ComplianceConstants.magmaAttribution,
          issuedAt: DateTime.tryParse(item['issued_at'] as String? ?? '') ??
              itemFetchedAt,
          fetchedAt: itemFetchedAt,
          freshness: effectiveFreshness,
          rawText: item['raw_text'] as String? ?? '',
          name: item['name'] as String? ?? '',
          hazardType: item['hazard_type'] as String? ?? '',
          region: item['region'] as String? ?? '',
          lat: (item['lat'] as num?)?.toDouble() ?? 0,
          lng: (item['lng'] as num?)?.toDouble() ?? 0,
          isSample: item['is_sample'] as bool? ?? false,
          sampleLabel: item['sample_label'] as String?,
        );
      }).toList();

      return MagmaStatusFeed(
        mode: map['mode'] as String? ?? 'cache',
        disclaimer:
            map['disclaimer'] as String? ?? ComplianceConstants.disclaimerFull,
        fetchedAt: fetchedAt,
        items: items,
        isFromCache: true,
        clientFreshness: offlineFreshness,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> savePoints(AssemblyPointListResult result) async {
    final fetchedAt = (result.fetchedAt ?? DateTime.now()).toUtc();
    final payload = <String, dynamic>{
      'fetched_at': fetchedAt.toIso8601String(),
      'community_summary': <String, dynamic>{
        'count': result.communitySummary.count,
        'total_capacity': result.communitySummary.totalCapacity,
      },
      'verified_summary': <String, dynamic>{
        'count': result.verifiedSummary.count,
        'total_capacity': result.verifiedSummary.totalCapacity,
      },
      'items': result.items
          .map(
            (p) => <String, dynamic>{
              'id': p.id,
              'name': p.name,
              'status': p.status.name,
              'category': p.category,
              'capacity': p.capacity,
              'has_water': p.hasWater,
              'has_sanitation': p.hasSanitation,
              'is_disability_accessible': p.isDisabilityAccessible,
              'lat': p.lat,
              'lng': p.lng,
              'address': p.address,
              'region_code': p.regionCode,
              'region_name': p.regionName,
              'distance_km': p.distanceKm,
            },
          )
          .toList(),
    };
    await _localCache.writeString(_pointsKey, jsonEncode(payload));
  }

  Future<AssemblyPointListResult?> readPoints({DateTime? now}) async {
    final raw = await _localCache.readString(_pointsKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final fetchedAt =
          DateTime.tryParse(map['fetched_at'] as String? ?? '') ??
              (await _localCache.readSavedAt(_pointsKey)) ??
              DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
      final items = (map['items'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map((p) {
        return AssemblyPoint(
          id: p['id'] as String? ?? '',
          name: p['name'] as String? ?? '',
          status: p['status'] == AssemblyPointStatus.verified.name
              ? AssemblyPointStatus.verified
              : AssemblyPointStatus.community,
          category: p['category'] as String? ?? 'lainnya',
          capacity: (p['capacity'] as num?)?.toInt() ?? 0,
          hasWater: p['has_water'] as bool? ?? false,
          hasSanitation: p['has_sanitation'] as bool? ?? false,
          isDisabilityAccessible: p['is_disability_accessible'] as bool? ?? false,
          lat: (p['lat'] as num?)?.toDouble() ?? 0,
          lng: (p['lng'] as num?)?.toDouble() ?? 0,
          address: p['address'] as String?,
          regionCode: p['region_code'] as String?,
          regionName: p['region_name'] as String?,
          distanceKm: (p['distance_km'] as num?)?.toDouble(),
        );
      }).toList();

      final comm =
          map['community_summary'] as Map<String, dynamic>? ?? const {};
      final ver =
          map['verified_summary'] as Map<String, dynamic>? ?? const {};

      return AssemblyPointListResult(
        items: items,
        communitySummary: StatusCapacitySummary(
          count: (comm['count'] as num?)?.toInt() ?? 0,
          totalCapacity: (comm['total_capacity'] as num?)?.toInt() ?? 0,
        ),
        verifiedSummary: StatusCapacitySummary(
          count: (ver['count'] as num?)?.toInt() ?? 0,
          totalCapacity: (ver['total_capacity'] as num?)?.toInt() ?? 0,
        ),
        fetchedAt: fetchedAt,
        isFromCache: true,
        clientFreshness: computeClientFreshness(fetchedAt, now: now) ==
                DataFreshness.fresh
            ? DataFreshness.cache
            : computeClientFreshness(fetchedAt, now: now),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> savePointDetail(AssemblyPoint point) async {
    final fetchedAt = (point.fetchedAt ?? DateTime.now()).toUtc();
    final payload = <String, dynamic>{
      'fetched_at': fetchedAt.toIso8601String(),
      'id': point.id,
      'name': point.name,
      'status': point.status.name,
      'category': point.category,
      'capacity': point.capacity,
      'has_water': point.hasWater,
      'has_sanitation': point.hasSanitation,
      'is_disability_accessible': point.isDisabilityAccessible,
      'lat': point.lat,
      'lng': point.lng,
      'address': point.address,
      'description': point.description,
      'region_code': point.regionCode,
      'region_name': point.regionName,
      'distance_km': point.distanceKm,
      'photos': point.photos
          .map(
            (ph) => <String, dynamic>{
              'id': ph.id,
              'point_id': ph.pointId,
              'content_type': ph.contentType,
              'url': ph.url,
            },
          )
          .toList(),
    };
    await _localCache.writeString(
      '$_pointDetailPrefix${point.id}',
      jsonEncode(payload),
    );
  }

  Future<AssemblyPoint?> readPointDetail(String id, {DateTime? now}) async {
    final raw = await _localCache.readString('$_pointDetailPrefix$id');
    if (raw == null || raw.isEmpty) return null;

    try {
      final p = jsonDecode(raw) as Map<String, dynamic>;
      final fetchedAt =
          DateTime.tryParse(p['fetched_at'] as String? ?? '') ??
              (await _localCache.readSavedAt('$_pointDetailPrefix$id')) ??
              DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
      final freshness = computeClientFreshness(fetchedAt, now: now);
      final offlineFreshness =
          freshness == DataFreshness.fresh ? DataFreshness.cache : freshness;
      final photos = (p['photos'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(
            (ph) => PointPhoto(
              id: ph['id'] as String? ?? '',
              pointId: ph['point_id'] as String? ?? id,
              contentType: ph['content_type'] as String? ?? 'image/jpeg',
              url: ph['url'] as String? ?? '',
            ),
          )
          .toList();

      return AssemblyPoint(
        id: p['id'] as String? ?? id,
        name: p['name'] as String? ?? '',
        status: p['status'] == AssemblyPointStatus.verified.name
            ? AssemblyPointStatus.verified
            : AssemblyPointStatus.community,
        category: p['category'] as String? ?? 'lainnya',
        capacity: (p['capacity'] as num?)?.toInt() ?? 0,
        hasWater: p['has_water'] as bool? ?? false,
        hasSanitation: p['has_sanitation'] as bool? ?? false,
        isDisabilityAccessible: p['is_disability_accessible'] as bool? ?? false,
        lat: (p['lat'] as num?)?.toDouble() ?? 0,
        lng: (p['lng'] as num?)?.toDouble() ?? 0,
        address: p['address'] as String?,
        description: p['description'] as String?,
        regionCode: p['region_code'] as String?,
        regionName: p['region_name'] as String?,
        distanceKm: (p['distance_km'] as num?)?.toDouble(),
        photos: photos,
        fetchedAt: fetchedAt,
        isFromCache: true,
        clientFreshness: offlineFreshness,
      );
    } catch (_) {
      return null;
    }
  }
}

final offlineHomeCacheProvider = Provider<OfflineHomeCache>((ref) {
  return OfflineHomeCache(ref.watch(localCacheProvider));
});
