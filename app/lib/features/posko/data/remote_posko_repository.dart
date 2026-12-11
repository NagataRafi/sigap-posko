import 'package:dio/dio.dart';

import '../../../core/network/api_error.dart';
import '../domain/posko_models.dart';
import '../domain/posko_repository.dart';

/// Implementasi remote (`dio`) menuju `/api/v1/posko/{id}/*`.
class RemotePoskoRepository implements PoskoRepository {
  const RemotePoskoRepository(this._dio);

  final Dio _dio;

  List<PoskoLogisticItem> _parseLogistics(Map<String, dynamic>? data) {
    final items = (data?['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    return items
        .map(
          (json) => PoskoLogisticItem(
            itemCode: json['item_code'] as String? ?? '',
            itemName: json['item_name'] as String? ?? '',
            category: json['category'] as String? ?? 'umum',
            quantity: (json['quantity'] as num?)?.toInt() ?? 0,
            unit: json['unit'] as String? ?? '',
            stockStatus: json['stock_status'] as String? ?? 'aman',
          ),
        )
        .toList();
  }

  List<PoskoShiftItem> _parseShifts(Map<String, dynamic>? data) {
    final shifts = (data?['shifts'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    return shifts
        .map(
          (json) => PoskoShiftItem(
            shiftName: json['shift_name'] as String? ?? '',
            volunteerName: json['volunteer_name'] as String? ?? '',
            roleLabel: json['role_label'] as String? ?? '',
            contactPhone: json['contact_phone'] as String?,
            startsAt: DateTime.tryParse(json['starts_at'] as String? ?? '') ??
                DateTime.now().toUtc(),
            endsAt: DateTime.tryParse(json['ends_at'] as String? ?? '') ??
                DateTime.now().toUtc(),
            notes: json['notes'] as String?,
          ),
        )
        .toList();
  }

  @override
  Future<List<PoskoLogisticItem>> fetchLogistics(String poskoId) async {
    try {
      final response =
          await _dio.get<Map<String, dynamic>>('/posko/$poskoId/logistics');
      return _parseLogistics(response.data);
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }

  @override
  Future<List<PoskoLogisticItem>> updateLogistics(
    String poskoId,
    List<PoskoLogisticItem> items,
  ) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/posko/$poskoId/logistics',
        data: <String, dynamic>{
          'items': items.map((e) => e.toJson()).toList(growable: false),
        },
      );
      return _parseLogistics(response.data);
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }

  @override
  Future<List<PoskoShiftItem>> fetchShifts(String poskoId) async {
    try {
      final response =
          await _dio.get<Map<String, dynamic>>('/posko/$poskoId/shifts');
      return _parseShifts(response.data);
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }

  @override
  Future<List<PoskoShiftItem>> updateShifts(
    String poskoId,
    List<PoskoShiftItem> shifts,
  ) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(
        '/posko/$poskoId/shifts',
        data: <String, dynamic>{
          'shifts': shifts.map((e) => e.toJson()).toList(growable: false),
        },
      );
      return _parseShifts(response.data);
    } catch (error) {
      throw ApiException.fromError(error);
    }
  }
}
