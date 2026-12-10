import 'package:dio/dio.dart';

import '../../../core/compliance/compliance_constants.dart';
import '../../../core/compliance/freshness_badge.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/offline_home_cache.dart';
import '../domain/magma_repository.dart';
import '../domain/magma_status_item.dart';

/// Implementasi remote (`dio`) menuju `GET /api/v1/magma/status`
/// dengan fallback ke [OfflineHomeCache] saat jaringan luring/timeout.
class RemoteMagmaRepository implements MagmaRepository {
  const RemoteMagmaRepository(this._dio, [this._offlineCache]);

  final Dio _dio;
  final OfflineHomeCache? _offlineCache;

  @override
  Future<MagmaStatusFeed> fetchStatuses({
    String? hazardType,
    String? region,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/magma/status',
        queryParameters: <String, dynamic>{
          if (hazardType != null && hazardType.isNotEmpty) 'type': hazardType,
          if (region != null && region.isNotEmpty) 'region': region,
        },
      );

      final data = response.data ?? const <String, dynamic>{};
      final rawItems = (data['items'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>();
      final fetchedAt =
          DateTime.tryParse(data['fetched_at'] as String? ?? '') ??
              DateTime.now().toUtc();
      final clientFreshness = computeClientFreshness(fetchedAt);

      final feed = MagmaStatusFeed(
        mode: data['mode'] as String? ?? 'real',
        disclaimer:
            data['disclaimer'] as String? ?? ComplianceConstants.disclaimerFull,
        fetchedAt: fetchedAt,
        items: rawItems.map(_parseItem).toList(),
        isFromCache: false,
        clientFreshness: clientFreshness,
      );

      if ((hazardType == null || hazardType.isEmpty) &&
          (region == null || region.isEmpty)) {
        await _offlineCache?.saveMagmaFeed(feed);
      }

      return feed;
    } catch (error) {
      final apiErr = ApiException.fromError(error);
      if (apiErr.code == 'NETWORK_ERROR' || apiErr.code == 'TIMEOUT') {
        final cached = await _offlineCache?.readMagmaFeed();
        if (cached != null) return cached;
      }
      throw apiErr;
    }
  }

  MagmaStatusItem _parseItem(Map<String, dynamic> json) {
    final coords = json['coordinates'] as Map<String, dynamic>? ?? const {};
    final fetchedAt = DateTime.tryParse(json['fetched_at'] as String? ?? '') ??
        DateTime.now().toUtc();
    final apiFreshness =
        DataFreshness.fromApiValue(json['freshness'] as String?);
    final clientFreshness = computeClientFreshness(fetchedAt);
    // Gunakan status terketat agar data kedaluwarsa tidak tampil sebagai 'Terbaru'.
    final effectiveFreshness = clientFreshness == DataFreshness.stale
        ? DataFreshness.stale
        : apiFreshness;

    return MagmaStatusItem(
      id: json['id'] as String? ?? '',
      source: json['source'] as String? ?? ComplianceConstants.magmaAttribution,
      issuedAt: DateTime.tryParse(json['issued_at'] as String? ?? '') ??
          fetchedAt,
      fetchedAt: fetchedAt,
      freshness: effectiveFreshness,
      rawText: json['raw_text'] as String? ?? '',
      name: json['name'] as String? ?? '',
      hazardType: json['hazard_type'] as String? ?? '',
      region: json['region'] as String? ?? '',
      lat: (coords['lat'] as num?)?.toDouble() ?? 0,
      lng: (coords['lng'] as num?)?.toDouble() ?? 0,
      isSample: json['is_sample'] as bool? ?? false,
      sampleLabel: json['sample_label'] as String?,
    );
  }
}
