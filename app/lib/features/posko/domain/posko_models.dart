class PoskoLogisticItem {
  const PoskoLogisticItem({
    required this.itemCode,
    required this.itemName,
    required this.quantity,
    required this.unit,
    required this.stockStatus,
  });

  final String itemCode;
  final String itemName;
  final int quantity;
  final String unit;
  final String stockStatus;
}

class PoskoShiftItem {
  const PoskoShiftItem({
    required this.shiftName,
    required this.volunteerName,
    required this.roleLabel,
    required this.startsAt,
    required this.endsAt,
  });

  final String shiftName;
  final String volunteerName;
  final String roleLabel;
  final DateTime startsAt;
  final DateTime endsAt;
}
