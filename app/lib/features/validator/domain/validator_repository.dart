import '../../points/domain/assembly_point.dart';
import 'validator_models.dart';

/// Kontrak repositori verifikasi relawan dan log audit (kontrak v2).
abstract interface class ValidatorRepository {
  Future<List<AssemblyPoint>> fetchQueue();
  Future<List<ValidationLogEntry>> fetchAuditLog();
  Future<void> approvePoint(
    String pointId, {
    required ValidatorApprovalChecklist checklist,
    String? notes,
  });
  Future<void> rejectPoint(String pointId, {required String reason});
}
