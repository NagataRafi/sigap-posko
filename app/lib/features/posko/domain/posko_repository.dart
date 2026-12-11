import 'posko_models.dart';

/// Kontrak repositori logistik dan jadwal piket posko (`GET`/`PUT`).
abstract interface class PoskoRepository {
  Future<List<PoskoLogisticItem>> fetchLogistics(String poskoId);
  Future<List<PoskoLogisticItem>> updateLogistics(
    String poskoId,
    List<PoskoLogisticItem> items,
  );
  Future<List<PoskoShiftItem>> fetchShifts(String poskoId);
  Future<List<PoskoShiftItem>> updateShifts(
    String poskoId,
    List<PoskoShiftItem> shifts,
  );
}
