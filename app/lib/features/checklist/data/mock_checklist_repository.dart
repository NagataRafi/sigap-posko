import '../domain/checklist_models.dart';
import '../domain/checklist_repository.dart';

/// Implementasi mock checklist kesiapsiagaan (`USE_MOCK=true`).
class MockChecklistRepository implements ChecklistRepository {
  const MockChecklistRepository();

  static const _groups = <ChecklistGroup>[
    ChecklistGroup(
      hazard: 'erupsi',
      level: 'siaga',
      title: 'Kesiapsiagaan Erupsi Gunung Api',
      source: 'Rujukan umum PVMBG & BNPB (perlu tinjauan manusia)',
      items: <ChecklistItem>[
        ChecklistItem(
          id: 'erupsi-01',
          label:
              'Siapkan masker N95/medis dan kacamata pelindung abu vulkanik',
          priority: 'wajib',
          vulnerableTags: <String>['lansia', 'balita'],
        ),
        ChecklistItem(
          id: 'erupsi-02',
          label: 'Simpan obat rutin dan dokumen penting dalam tas siaga tahan air',
          priority: 'wajib',
          vulnerableTags: <String>['lansia', 'disabilitas'],
        ),
        ChecklistItem(
          id: 'erupsi-03',
          label: 'Siapkan stok air minum tertutup dan makanan siap santap 3 hari',
          priority: 'wajib',
          vulnerableTags: <String>['balita'],
        ),
        ChecklistItem(
          id: 'erupsi-04',
          label: 'Catat rute evakuasi terpendek menuju titik kumpul terdekat',
          priority: 'dianjurkan',
          vulnerableTags: <String>['disabilitas'],
        ),
      ],
    ),
    ChecklistGroup(
      hazard: 'gempa',
      level: 'umum',
      title: 'Kesiapsiagaan Gempa Bumi & Tsunami',
      source: 'Rujukan umum BNPB & BMKG (konten tsunami perlu dilengkapi & ditinjau)',
      items: <ChecklistItem>[
        ChecklistItem(
          id: 'gempa-01',
          label: 'Amankan lemari dan perabot berat agar tidak roboh saat guncangan',
          priority: 'wajib',
          vulnerableTags: <String>['lansia', 'balita'],
        ),
        ChecklistItem(
          id: 'gempa-02',
          label: 'Siapkan peluit darurat, senter, dan baterai cadangan',
          priority: 'wajib',
          vulnerableTags: <String>['disabilitas'],
        ),
        ChecklistItem(
          id: 'gempa-03',
          label: 'Sepakati titik kumpul keluarga di ruang terbuka aman bangunan',
          priority: 'dianjurkan',
          vulnerableTags: <String>['lansia', 'balita', 'disabilitas'],
        ),
      ],
    ),
    ChecklistGroup(
      hazard: 'longsor',
      level: 'waspada',
      title: 'Kesiapsiagaan Gerakan Tanah / Longsor',
      source: 'Rujukan umum PVMBG & BNPB (perlu tinjauan manusia)',
      items: <ChecklistItem>[
        ChecklistItem(
          id: 'longsor-01',
          label: 'Pantau retakan tanah di sekitar lereng dan saluran air tersumbat',
          priority: 'wajib',
          vulnerableTags: <String>['lansia'],
        ),
        ChecklistItem(
          id: 'longsor-02',
          label: 'Siapkan alas kaki tahan lumpur dan jas hujan di dekat pintu keluar',
          priority: 'wajib',
          vulnerableTags: <String>['balita', 'disabilitas'],
        ),
        ChecklistItem(
          id: 'longsor-03',
          label: 'Koordinasikan pendamping evakuasi bagi anggota keluarga berkebutuhan khusus',
          priority: 'wajib',
          vulnerableTags: <String>['lansia', 'disabilitas'],
        ),
      ],
    ),
  ];

  @override
  Future<List<ChecklistGroup>> fetchChecklists({
    String? hazard,
    String? level,
  }) async {
    if (hazard == null || hazard.isEmpty) return _groups;
    return _groups.where((g) => g.hazard == hazard).toList(growable: false);
  }
}
