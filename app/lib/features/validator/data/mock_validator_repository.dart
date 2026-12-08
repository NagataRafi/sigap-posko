import '../../../core/theme/point_status_tokens.dart';
import '../../points/domain/assembly_point.dart';
import '../domain/validator_models.dart';
import '../domain/validator_repository.dart';

/// Implementasi mock antrean validator (`USE_MOCK=true`).
class MockValidatorRepository implements ValidatorRepository {
  const MockValidatorRepository();

  @override
  Future<List<AssemblyPoint>> fetchQueue() async {
    return const <AssemblyPoint>[
      AssemblyPoint(
        id: 'pt-002',
        name: 'Lapangan SMPN 2 Pakem',
        status: AssemblyPointStatus.community,
        category: 'sekolah',
        capacity: 200,
        hasWater: true,
        hasSanitation: false,
        isDisabilityAccessible: false,
        lat: -7.6588,
        lng: 110.4184,
        address: 'Pakembinangun, Pakem, Sleman',
      ),
    ];
  }

  @override
  Future<List<ValidationLogEntry>> fetchAuditLog() async {
    return <ValidationLogEntry>[
      ValidationLogEntry(
        id: 'audit-001',
        pointId: 'pt-001',
        action: 'approve',
        previousStatus: 'community',
        newStatus: 'verified_volunteer',
        createdAt: DateTime.utc(2026, 12, 8, 7, 30),
        reason: 'Pengecekan lapangan selesai (data contoh).',
      ),
    ];
  }

  @override
  Future<void> approvePoint(String pointId, {String? notes}) async {}

  @override
  Future<void> rejectPoint(String pointId, {required String reason}) async {}
}
