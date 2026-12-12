import 'package:dio/dio.dart';

import '../errors/failure.dart';

abstract final class ErrorMapper {
  static Failure mapDioException(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const TimeoutFailure(
          message:
              'The request timed out. If the backend is waking up from idle, please wait a moment and try again.',
        );
      case DioExceptionType.connectionError:
        return const NetworkFailure(
          message:
              'Unable to reach the BillPilot backend. Verify the server is running.',
        );
      case DioExceptionType.cancel:
        return const UnknownFailure(message: 'The request was cancelled.');
      case DioExceptionType.badCertificate:
        return const NetworkFailure(
          message:
              'Secure connection failed due to an invalid TLS certificate.',
        );
      case DioExceptionType.badResponse:
        return _mapStatusResponse(error.response);
      case DioExceptionType.unknown:
        return const NetworkFailure(
          message:
              'A network error occurred while communicating with the backend.',
        );
    }
  }

  static Failure _mapStatusResponse(Response<dynamic>? response) {
    final statusCode = response?.statusCode ?? 500;
    final data = response?.data;
    final requestId = _extractRequestId(data, response);
    final detail = _extractDetailMessage(data);

    switch (statusCode) {
      case 400:
        return ValidationFailure(
          message: detail ?? 'Invalid request.',
          statusCode: 400,
          requestId: requestId,
        );
      case 401:
        return UnauthorizedFailure(
          message: detail ?? 'Authentication expired or invalid.',
          requestId: requestId,
        );
      case 403:
        return ForbiddenFailure(
          message: detail ?? 'Access denied.',
          requestId: requestId,
        );
      case 404:
        return NotFoundFailure(
          message: detail ?? 'The requested resource was not found.',
          requestId: requestId,
        );
      case 409:
        return ConflictFailure(
          message:
              detail ??
              'The request conflicts with the current resource state.',
          requestId: requestId,
        );
      case 422:
        return ValidationFailure(
          message: detail ?? 'Validation failed for the submitted input.',
          statusCode: 422,
          requestId: requestId,
        );
      case 429:
        return RateLimitFailure(
          message:
              detail ?? 'Rate limit exceeded. Please wait before retrying.',
          requestId: requestId,
        );
      case 500:
      case 502:
      case 503:
      case 504:
        return ServerFailure(
          message:
              detail ?? 'BillPilot backend service is temporarily unavailable.',
          statusCode: statusCode,
          requestId: requestId,
        );
      default:
        return UnknownFailure(
          message: detail ?? 'Unexpected error (HTTP $statusCode).',
          statusCode: statusCode,
          requestId: requestId,
        );
    }
  }

  static String? _extractRequestId(dynamic data, Response<dynamic>? response) {
    if (data is Map<String, dynamic> && data['request_id'] is String) {
      return data['request_id'] as String;
    }
    return response?.headers.value('X-Request-ID');
  }

  static String? _extractDetailMessage(dynamic data) {
    if (data is Map<String, dynamic>) {
      final detail = data['detail'];
      if (detail is String && detail.trim().isNotEmpty) {
        return detail;
      }
      if (detail is List && detail.isNotEmpty) {
        final first = detail.first;
        if (first is Map<String, dynamic> && first['msg'] is String) {
          return first['msg'] as String;
        }
      }
    }
    return null;
  }
}
