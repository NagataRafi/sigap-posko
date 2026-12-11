class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.label,
    required this.priority,
    required this.vulnerableTags,
  });

  final String id;
  final String label;
  final String priority;
  final List<String> vulnerableTags;
}

class ChecklistGroup {
  const ChecklistGroup({
    required this.hazard,
    required this.level,
    required this.title,
    required this.items,
    this.source,
  });

  final String hazard;
  final String level;
  final String title;
  final List<ChecklistItem> items;

  /// Sumber rujukan kelompok item checklist (mis. BNPB / PVMBG).
  final String? source;

  /// Label sumber rujukan bawaan bila backend belum mengirim field `source`.
  String get displaySource =>
      (source != null && source!.trim().isNotEmpty)
          ? source!
          : switch (hazard) {
              'erupsi' => 'Rujukan umum PVMBG & BNPB (perlu tinjauan manusia)',
              'gempa' => 'Rujukan umum BNPB & BMKG (perlu tinjauan manusia)',
              'longsor' => 'Rujukan umum PVMBG & BNPB (perlu tinjauan manusia)',
              _ => 'Panduan kesiapsiagaan komunitas (perlu tinjauan manusia)',
            };
}
