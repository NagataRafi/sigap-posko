import '../domain/posko_models.dart';
import '../domain/posko_repository.dart';

/// Implementasi mock posko (`USE_MOCK=true`) dengan penyimpanan di memori.
class MockPoskoRepository implements PoskoRepository {
  MockPoskoRepository();

  final Map<String, List<PoskoLogisticItem>> _logisticsByPosko =
      <String, List<PoskoLogisticItem>>{};
  final Map<String, List<PoskoShiftItem>> _shiftsByPosko =
      <String, List<PoskoShiftItem>>{};

  List<PoskoLogisticItem> _defaultLogistics() => const <PoskoLogisticItem>[
        PoskoLogisticItem(
          itemCode: 'masker',
          itemName: 'Masker Medis / N95',
          category: 'kesehatan',
          quantity: 250,
          unit: 'pcs',
          stockStatus: 'aman',
        ),
        PoskoLogisticItem(
          itemCode: 'air_bersih',
          itemName: 'Air Bersih',
          category: 'konsumsi',
          quantity: 40,
          unit: 'galon',
          stockStatus: 'menipis',
        ),
        PoskoLogisticItem(
          itemCode: 'obat_dasar',
          itemName: 'Obat Dasar & P3K',
          category: 'kesehatan',
          quantity: 12,
          unit: 'paket',
          stockStatus: 'aman',
        ),
        PoskoLogisticItem(
          itemCode: 'alat_komunikasi',
          itemName: 'Alat Komunikasi (HT / Radio)',
          category: 'komunikasi',
          quantity: 4,
          unit: 'unit',
          stockStatus: 'menipis',
        ),
      ];

  List<PoskoShiftItem> _defaultShifts() => <PoskoShiftItem>[
        PoskoShiftItem(
          shiftName: 'Piket Pagi',
          volunteerName: 'Relawan A (Contoh)',
          roleLabel: 'Koordinator Posko',
          contactPhone: '0812-0000-0001',
          startsAt: DateTime.utc(2026, 12, 11, 0, 0),
          endsAt: DateTime.utc(2026, 12, 11, 8, 0),
          notes: 'Pencatatan logistik masuk dan serah terima HT.',
        ),
        PoskoShiftItem(
          shiftName: 'Piket Sore',
          volunteerName: 'Relawan B (Contoh)',
          roleLabel: 'Logistik & Dapur Umum',
          contactPhone: '0812-0000-0002',
          startsAt: DateTime.utc(2026, 12, 11, 8, 0),
          endsAt: DateTime.utc(2026, 12, 11, 16, 0),
        ),
      ];

  @override
  Future<List<PoskoLogisticItem>> fetchLogistics(String poskoId) async {
    return List<PoskoLogisticItem>.unmodifiable(
      _logisticsByPosko[poskoId] ?? _defaultLogistics(),
    );
  }

  @override
  Future<List<PoskoLogisticItem>> updateLogistics(
    String poskoId,
    List<PoskoLogisticItem> items,
  ) async {
    _logisticsByPosko[poskoId] = List<PoskoLogisticItem>.from(items);
    return List<PoskoLogisticItem>.unmodifiable(_logisticsByPosko[poskoId]!);
  }

  @override
  Future<List<PoskoShiftItem>> fetchShifts(String poskoId) async {
    return List<PoskoShiftItem>.unmodifiable(
      _shiftsByPosko[poskoId] ?? _defaultShifts(),
    );
  }

  @override
  Future<List<PoskoShiftItem>> updateShifts(
    String poskoId,
    List<PoskoShiftItem> shifts,
  ) async {
    _shiftsByPosko[poskoId] = List<PoskoShiftItem>.from(shifts);
    return List<PoskoShiftItem>.unmodifiable(_shiftsByPosko[poskoId]!);
  }
}
