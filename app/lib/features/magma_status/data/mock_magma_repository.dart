import '../../../core/compliance/compliance_constants.dart';
import '../../../core/compliance/freshness_badge.dart';
import '../domain/magma_repository.dart';
import '../domain/magma_status_item.dart';

/// Implementasi mock untuk pengembangan kerangka UI (`USE_MOCK=true`).
class MockMagmaRepository implements MagmaRepository {
  const MockMagmaRepository();

  @override
  Future<MagmaStatusFeed> fetchStatuses({
    String? hazardType,
    String? region,
  }) async {
    final now = DateTime.utc(2026, 12, 8, 8, 40);
    final allItems = <MagmaStatusItem>[
      MagmaStatusItem(
        id: 'mock-merapi-01',
        source: ComplianceConstants.magmaAttribution,
        issuedAt: now.subtract(const Duration(minutes: 10)),
        fetchedAt: now,
        freshness: DataFreshness.fresh,
        rawText:
            'Gunung Merapi — Tingkat Aktivitas Level III (Siaga). '
            'Data contoh kerangka untuk pengujian tampilan verbatim.',
        name: 'Gunung Merapi',
        hazardType: 'gunung_api',
        region: 'DI Yogyakarta & Jawa Tengah',
        lat: -7.5407,
        lng: 110.4457,
        isSample: true,
        sampleLabel: 'Data Contoh (Mock)',
      ),
      MagmaStatusItem(
        id: 'mock-semeru-02',
        source: ComplianceConstants.magmaAttribution,
        issuedAt: now.subtract(const Duration(hours: 2)),
        fetchedAt: now.subtract(const Duration(minutes: 45)),
        freshness: DataFreshness.cache,
        rawText:
            'Gunung Semeru — Tingkat Aktivitas Level II (Waspada). '
            'Data contoh kerangka untuk verifikasi penanda Cache.',
        name: 'Gunung Semeru',
        hazardType: 'gunung_api',
        region: 'Jawa Timur',
        lat: -8.1077,
        lng: 112.9224,
        isSample: true,
        sampleLabel: 'Data Contoh (Mock)',
      ),
    ];

    final filtered = allItems.where((item) {
      final matchType = hazardType == null ||
          hazardType.isEmpty ||
          item.hazardType == hazardType;
      final matchRegion = region == null ||
          region.isEmpty ||
          item.region.toLowerCase().contains(region.toLowerCase());
      return matchType && matchRegion;
    }).toList();

    return MagmaStatusFeed(
      mode: 'mock',
      disclaimer: ComplianceConstants.disclaimerFull,
      fetchedAt: now,
      items: filtered,
    );
  }
}
