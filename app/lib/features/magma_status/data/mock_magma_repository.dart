import '../../../core/compliance/compliance_constants.dart';
import '../../../core/compliance/freshness_badge.dart';
import '../domain/magma_repository.dart';
import '../domain/magma_status_item.dart';

/// Implementasi mock untuk pengembangan UI (`USE_MOCK=true`).
class MockMagmaRepository implements MagmaRepository {
  const MockMagmaRepository();

  @override
  Future<MagmaStatusFeed> fetchStatuses({
    String? hazardType,
    String? region,
  }) async {
    final now = DateTime.now().toUtc();
    final allItems = <MagmaStatusItem>[
      MagmaStatusItem(
        id: 'mock-merapi-01',
        source: ComplianceConstants.magmaAttribution,
        issuedAt: now.subtract(const Duration(minutes: 10)),
        fetchedAt: now,
        freshness: DataFreshness.fresh,
        rawText:
            'Gunung Merapi — Tingkat Aktivitas Level III (Siaga). '
            'Teramati guguran lava pijar ke arah barat daya sejauh 1.500 m.',
        name: 'Gunung Merapi',
        hazardType: 'gunung_api',
        region: 'DI Yogyakarta & Jawa Tengah',
        lat: -7.5407,
        lng: 110.4457,
        isSample: true,
        sampleLabel: 'Data contoh',
      ),
      MagmaStatusItem(
        id: 'mock-semeru-02',
        source: ComplianceConstants.magmaAttribution,
        issuedAt: now.subtract(const Duration(hours: 2)),
        fetchedAt: now.subtract(const Duration(minutes: 45)),
        freshness: DataFreshness.cache,
        rawText:
            'Gunung Semeru — Tingkat Aktivitas Level II (Waspada). '
            'Masyarakat diimbau tidak beraktivitas di sektor tenggara.',
        name: 'Gunung Semeru',
        hazardType: 'gunung_api',
        region: 'Jawa Timur',
        lat: -8.1077,
        lng: 112.9224,
        isSample: true,
        sampleLabel: 'Data contoh',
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
      isFromCache: false,
      clientFreshness: DataFreshness.fresh,
    );
  }
}
