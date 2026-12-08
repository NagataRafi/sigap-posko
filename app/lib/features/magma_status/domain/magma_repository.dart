import 'magma_status_item.dart';

/// Kontrak repositori data status kebencanaan geologi MAGMA (via server SIGAP-Posko).
abstract interface class MagmaRepository {
  Future<MagmaStatusFeed> fetchStatuses({
    String? hazardType,
    String? region,
  });
}
