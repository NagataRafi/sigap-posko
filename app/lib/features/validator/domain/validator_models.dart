class ValidationLogEntry {
  const ValidationLogEntry({
    required this.id,
    required this.pointId,
    required this.action,
    required this.previousStatus,
    required this.newStatus,
    required this.createdAt,
    this.reason,
  });

  final String id;
  final String pointId;
  final String action;
  final String previousStatus;
  final String newStatus;
  final DateTime createdAt;
  final String? reason;
}
