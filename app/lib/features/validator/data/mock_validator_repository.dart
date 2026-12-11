import '../../../core/theme/point_status_tokens.dart';
import '../../points/domain/assembly_point.dart';
import '../domain/validator_models.dart';
import '../domain/validator_repository.dart';

/// Implementasi mock antrean validator (`USE_MOCK=true`).
class MockValidatorRepository implements ValidatorRepository {
  MockValidatorRepository();

  final List<AssemblyPoint> _queue = <AssemblyPoint>[
    const AssemblyPoint(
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
      description: 'Usulan warga untuk titik kumpul terbuka sementara.',
      regionCode: '34.04',
      regionName: 'Kabupaten Sleman, DI Yogyakarta',
    ),
    const AssemblyPoint(
      id: '22222222-2222-4222-8222-222222222203',
      name: 'Balai Padukuhan Hargobinangun',
      status: AssemblyPointStatus.community,
      category: 'balai_desa',
      capacity: 150,
      hasWater: true,
      hasSanitation: true,
      isDisabilityAccessible: true,
      lat: -7.6120,
      lng: 110.4260,
      address: 'Hargobinangun, Pakem, Sleman',
      description: 'Halaman luas dengan akses jalan datar dan tandon air.',
      regionCode: '34.04',
      regionName: 'Kabupaten Sleman, DI Yogyakarta',
    ),
  ];

  final List<ValidationLogEntry> _audit = <ValidationLogEntry>[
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

  final List<PointReport> _reports = <PointReport>[
    PointReport(
      id: '44444444-4444-4444-8444-444444444401',
      pointId: '22222222-2222-4222-8222-222222222201',
      type: PointReportType.signFaded,
      status: 'open',
      createdAt: DateTime.utc(2026, 12, 10, 6, 30),
      note: 'Papan penunjuk arah di pertigaan utara mulai pudar.',
    ),
    PointReport(
      id: '44444444-4444-4444-8444-444444444402',
      pointId: '22222222-2222-4222-8222-222222222202',
      type: PointReportType.routeBlocked,
      status: 'resolved',
      createdAt: DateTime.utc(2026, 12, 9, 14, 15),
      note: 'Dahan pohon sempat menghalangi jalur timur, sudah dibersihkan.',
    ),
  ];

  @override
  Future<List<AssemblyPoint>> fetchQueue() async {
    return List<AssemblyPoint>.unmodifiable(_queue);
  }

  @override
  Future<List<ValidationLogEntry>> fetchAuditLog() async {
    return List<ValidationLogEntry>.unmodifiable(_audit);
  }

  @override
  Future<List<PointReport>> fetchReports({String? status}) async {
    if (status == null || status.isEmpty) {
      return List<PointReport>.unmodifiable(_reports);
    }
    return _reports.where((r) => r.status == status).toList(growable: false);
  }

  @override
  Future<void> approvePoint(
    String pointId, {
    required ValidatorApprovalChecklist checklist,
    String? notes,
  }) async {
    _queue.removeWhere((p) => p.id == pointId);
    _audit.insert(
      0,
      ValidationLogEntry(
        id: 'audit-${DateTime.now().millisecondsSinceEpoch}',
        pointId: pointId,
        action: 'approve',
        previousStatus: 'community',
        newStatus: 'verified_volunteer',
        createdAt: DateTime.now().toUtc(),
        reason: notes,
        checklistSnapshot: checklist.toJson(),
      ),
    );
  }

  @override
  Future<void> rejectPoint(String pointId, {required String reason}) async {
    _queue.removeWhere((p) => p.id == pointId);
    _audit.insert(
      0,
      ValidationLogEntry(
        id: 'audit-${DateTime.now().millisecondsSinceEpoch}',
        pointId: pointId,
        action: 'reject',
        previousStatus: 'community',
        newStatus: 'rejected',
        createdAt: DateTime.now().toUtc(),
        reason: reason,
      ),
    );
  }
}
