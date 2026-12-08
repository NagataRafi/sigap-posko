import 'package:dio/dio.dart';

import '../domain/posko_models.dart';
import '../domain/posko_repository.dart';

/// Implementasi remote (stub `dio`) menuju `/api/v1/posko/{id}/*`.
class RemotePoskoRepository implements PoskoRepository {
  const RemotePoskoRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<PoskoLogisticItem>> fetchLogistics(String poskoId) async {
    final response =
        await _dio.get<Map<String, dynamic>>('/posko/$poskoId/logistics');
    final items = (response.data?['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    return items
        .map(
          (json) => PoskoLogisticItem(
            itemCode: json['item_code'] as String? ?? '',
            itemName: json['item_name'] as String? ?? '',
            quantity: (json['quantity'] as num?)?.toInt() ?? 0,
            unit: json['unit'] as String? ?? '',
            stockStatus: json['stock_status'] as String? ?? 'aman',
          ),
        )
        .toList();
  }

  @override
  Future<List<PoskoShiftItem>> fetchShifts(String poskoId) async {
    final response =
        await _dio.get<Map<String, dynamic>>('/posko/$poskoId/shifts');
    final shifts = (response.data?['shifts'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    return shifts
        .map(
          (json) => PoskoShiftItem(
            shiftName: json['shift_name'] as String? ?? '',
            volunteerName: json['volunteer_name'] as String? ?? '',
            roleLabel: json['role_label'] as String? ?? '',
            startsAt: DateTime.tryParse(json['starts_at'] as String? ?? '') ??
                DateTime.now().toUtc(),
            endsAt: DateTime.tryParse(json['ends_at'] as String? ?? '') ??
                DateTime.now().toUtc(),
          ),
        )
        .toList();
  }
}
