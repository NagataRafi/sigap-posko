class ValidatorApprovalChecklist {
  const ValidatorApprovalChecklist({
    required this.capacityOk,
    required this.waterOk,
    required this.toiletOk,
    required this.disabilityAccessOk,
    required this.fireProtectionOk,
    required this.hazardDistanceOk,
  });

  final bool capacityOk;
  final bool waterOk;
  final bool toiletOk;
  final bool disabilityAccessOk;
  final bool fireProtectionOk;
  final bool hazardDistanceOk;

  Map<String, bool> toJson() => <String, bool>{
        'capacity_ok': capacityOk,
        'water_ok': waterOk,
        'toilet_ok': toiletOk,
        'disability_access_ok': disabilityAccessOk,
        'fire_protection_ok': fireProtectionOk,
        'hazard_distance_ok': hazardDistanceOk,
      };
}

class ValidationLogEntry {
  const ValidationLogEntry({
    required this.id,
    required this.pointId,
    required this.action,
    required this.previousStatus,
    required this.newStatus,
    required this.createdAt,
    this.reason,
    this.checklistSnapshot,
  });

  final String id;
  final String pointId;
  final String action;
  final String previousStatus;
  final String newStatus;
  final DateTime createdAt;
  final String? reason;
  final Map<String, bool>? checklistSnapshot;
}
