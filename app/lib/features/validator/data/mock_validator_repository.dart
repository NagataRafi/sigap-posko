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
        id: '22222222-2222-4222-8222-222222222202',
        name: 'Lapangan SMPN 2 Pakem',
        status: AssemblyPointStatus.community,
        category: 'lapangan',
        capacity: 200,
        hasWater: true,
        hasSanitation: false,
        isDisabilityAccessible: false,
        lat: -7.6695,
        lng: 110.4175,
        address: 'Pakembinangun, Pakem, Sleman',
        regionCode: '34.04',
        regionName: 'Kabupaten Sleman, DI Yogyakarta',
      ),
    ];
  }

  @override
  Future<List<ValidationLogEntry>> fetchAuditLog() async {
    return <ValidationLogEntry>[
      ValidationLogEntry(
        id: '33333333-3333-4333-8333-333333333301',
        pointId: '22222222-2222-4222-8222-222222222201',
        action: 'approve',
        previousStatus: 'community',
        newStatus: 'verified_volunteer',
        createdAt: DateTime.utc(2026, 12, 8, 8, 0),
        reason: 'Verifikasi fisik lengkap (data contoh).',
        checklistSnapshot: const <String, bool>{
          'capacity_ok': true,
          'water_ok': true,
          'toilet_ok': true,
          'disability_access_ok': true,
          'fire_protection_ok': true,
          'hazard_distance_ok': true,
        },
      ),
    ];
  }

  @override
  Future<void> approvePoint(
    String pointId, {
    required ValidatorApprovalChecklist checklist,
    String? notes,
  }) async {}

  @override
  Future<void> rejectPoint(String pointId, {required String reason}) async {}
}
