class AppException implements Exception {
  const AppException({required this.message, this.statusCode, this.requestId});

  final String message;
  final int? statusCode;
  final String? requestId;

  @override
  String toString() => 'AppException($statusCode): $message';
}
