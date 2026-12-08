import '../domain/posko_models.dart';
import '../domain/posko_repository.dart';

/// Implementasi mock posko (`USE_MOCK=true`).
class MockPoskoRepository implements PoskoRepository {
  const MockPoskoRepository();

  @override
  Future<List<PoskoLogisticItem>> fetchLogistics(String poskoId) async {
    return const <PoskoLogisticItem>[
      PoskoLogisticItem(
        itemCode: 'masker',
        itemName: 'Masker Medis / N95',
        quantity: 250,
        unit: 'pcs',
        stockStatus: 'aman',
      ),
      PoskoLogisticItem(
        itemCode: 'air_bersih',
        itemName: 'Air Bersih',
        quantity: 40,
        unit: 'galon',
        stockStatus: 'menipis',
      ),
    ];
  }

  @override
  Future<List<PoskoShiftItem>> fetchShifts(String poskoId) async {
    return <PoskoShiftItem>[
      PoskoShiftItem(
        shiftName: 'Piket Pagi',
        volunteerName: 'Relawan A (Contoh)',
        roleLabel: 'Koordinator Posko',
        startsAt: DateTime.utc(2026, 12, 8, 1, 0),
        endsAt: DateTime.utc(2026, 12, 8, 9, 0),
      ),
    ];
  }
}
