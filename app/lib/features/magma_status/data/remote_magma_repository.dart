import 'package:dio/dio.dart';

import '../../../core/compliance/compliance_constants.dart';
import '../../../core/compliance/freshness_badge.dart';
import '../domain/magma_repository.dart';
import '../domain/magma_status_item.dart';

/// Implementasi remote (stub `dio`) menuju `GET /api/v1/magma/status`.
class RemoteMagmaRepository implements MagmaRepository {
  const RemoteMagmaRepository(this._dio);

  final Dio _dio;

  @override
  Future<MagmaStatusFeed> fetchStatuses({
    String? hazardType,
    String? region,
  }) async {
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

    return MagmaStatusFeed(
      mode: data['mode'] as String? ?? 'real',
      disclaimer:
          data['disclaimer'] as String? ?? ComplianceConstants.disclaimerFull,
      fetchedAt: DateTime.tryParse(data['fetched_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      items: rawItems.map(_parseItem).toList(),
    );
  }

  MagmaStatusItem _parseItem(Map<String, dynamic> json) {
    final coords = json['coordinates'] as Map<String, dynamic>? ?? const {};
    return MagmaStatusItem(
      id: json['id'] as String? ?? '',
      source: json['source'] as String? ?? ComplianceConstants.magmaAttribution,
      issuedAt: DateTime.tryParse(json['issued_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      fetchedAt: DateTime.tryParse(json['fetched_at'] as String? ?? '') ??
          DateTime.now().toUtc(),
      freshness: DataFreshness.fromApiValue(json['freshness'] as String?),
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
