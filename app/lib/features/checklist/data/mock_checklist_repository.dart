import '../domain/checklist_models.dart';
import '../domain/checklist_repository.dart';

/// Implementasi mock checklist kesiapsiagaan (`USE_MOCK=true`).
class MockChecklistRepository implements ChecklistRepository {
  const MockChecklistRepository();

  @override
  Future<List<ChecklistGroup>> fetchChecklists({
    String? hazard,
    String? level,
  }) async {
    const groups = <ChecklistGroup>[
      ChecklistGroup(
        hazard: 'erupsi',
        level: 'siaga',
        title: 'Kesiapsiagaan Erupsi Gunung Api (Contoh)',
        items: <ChecklistItem>[
          ChecklistItem(
            id: 'chk-01',
            label: 'Siapkan masker N95/medis dan kacamata pelindung abu vulkanik',
            priority: 'wajib',
            vulnerableTags: <String>['lansia', 'balita'],
          ),
          ChecklistItem(
            id: 'chk-02',
            label: 'Simpan obat rutin dan dokumen penting dalam tas siaga',
            priority: 'wajib',
            vulnerableTags: <String>['lansia', 'disabilitas'],
          ),
        ],
      ),
    ];

    if (hazard == null || hazard.isEmpty) return groups;
    return groups.where((g) => g.hazard == hazard).toList();
  }
}
