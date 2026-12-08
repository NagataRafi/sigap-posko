/// Representasi galat API sesuai format seragam backend:
/// `{"error": {"code": "...", "message": "..."}}`.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
  });

  final String code;
  final String message;
  final int? statusCode;

  @override
  String toString() => 'ApiException($code, status=$statusCode): $message';
}
