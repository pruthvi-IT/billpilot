import 'package:equatable/equatable.dart';

sealed class Failure extends Equatable {
  const Failure({required this.message, this.statusCode, this.requestId});

  final String message;
  final int? statusCode;
  final String? requestId;

  @override
  List<Object?> get props => [message, statusCode, requestId];
}

final class NetworkFailure extends Failure {
  const NetworkFailure({required super.message, super.requestId});
}

final class TimeoutFailure extends Failure {
  const TimeoutFailure({required super.message, super.requestId});
}

final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure({
    required super.message,
    super.statusCode = 401,
    super.requestId,
  });
}

final class ForbiddenFailure extends Failure {
  const ForbiddenFailure({
    required super.message,
    super.statusCode = 403,
    super.requestId,
  });
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure({
    required super.message,
    super.statusCode = 404,
    super.requestId,
  });
}

final class ConflictFailure extends Failure {
  const ConflictFailure({
    required super.message,
    super.statusCode = 409,
    super.requestId,
  });
}

final class ValidationFailure extends Failure {
  const ValidationFailure({
    required super.message,
    super.statusCode = 422,
    super.requestId,
  });
}

final class RateLimitFailure extends Failure {
  const RateLimitFailure({
    required super.message,
    super.statusCode = 429,
    super.requestId,
  });
}

final class ServerFailure extends Failure {
  const ServerFailure({
    required super.message,
    super.statusCode,
    super.requestId,
  });
}

final class UnknownFailure extends Failure {
  const UnknownFailure({
    required super.message,
    super.statusCode,
    super.requestId,
  });
}
