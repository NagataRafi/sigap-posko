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
  });

  final String hazard;
  final String level;
  final String title;
  final List<ChecklistItem> items;
}
