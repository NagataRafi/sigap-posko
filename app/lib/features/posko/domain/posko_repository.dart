import 'posko_models.dart';

/// Kontrak repositori logistik dan jadwal piket posko.
abstract interface class PoskoRepository {
  Future<List<PoskoLogisticItem>> fetchLogistics(String poskoId);
  Future<List<PoskoShiftItem>> fetchShifts(String poskoId);
}
