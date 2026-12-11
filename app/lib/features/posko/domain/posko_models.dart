class PoskoLogisticItem {
  const PoskoLogisticItem({
    required this.itemCode,
    required this.itemName,
    required this.quantity,
    required this.unit,
    required this.stockStatus,
    this.category = 'umum',
  });

  final String itemCode;
  final String itemName;
  final int quantity;
  final String unit;
  final String stockStatus;
  final String category;

  PoskoLogisticItem copyWith({
    String? itemCode,
    String? itemName,
    int? quantity,
    String? unit,
    String? stockStatus,
    String? category,
  }) {
    return PoskoLogisticItem(
      itemCode: itemCode ?? this.itemCode,
      itemName: itemName ?? this.itemName,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      stockStatus: stockStatus ?? this.stockStatus,
      category: category ?? this.category,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'item_code': itemCode,
        'item_name': itemName,
        'category': category,
        'quantity': quantity,
        'unit': unit,
        'stock_status': stockStatus,
      };
}

class PoskoShiftItem {
  const PoskoShiftItem({
    required this.shiftName,
    required this.volunteerName,
    required this.roleLabel,
    required this.startsAt,
    required this.endsAt,
    this.contactPhone,
    this.notes,
  });

  final String shiftName;
  final String volunteerName;
  final String roleLabel;
  final DateTime startsAt;
  final DateTime endsAt;
  final String? contactPhone;
  final String? notes;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'shift_name': shiftName,
        'volunteer_name': volunteerName,
        'role_label': roleLabel,
        'contact_phone': contactPhone,
        'starts_at': startsAt.toUtc().toIso8601String(),
        'ends_at': endsAt.toUtc().toIso8601String(),
        'notes': notes,
      };
}
