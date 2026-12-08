import 'checklist_models.dart';

/// Kontrak repositori daftar periksa kesiapsiagaan.
abstract interface class ChecklistRepository {
  Future<List<ChecklistGroup>> fetchChecklists({
    String? hazard,
    String? level,
  });
}
