import 'package:billpilot/core/config/app_config.dart';
import 'package:billpilot/core/errors/failure.dart';
import 'package:billpilot/core/network/auth_interceptor.dart';
import 'package:billpilot/core/network/auth_session_manager.dart';
import 'package:billpilot/core/network/error_mapper.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRequestHandler extends RequestInterceptorHandler {
  @override
  void next(RequestOptions requestOptions) {}
}

class _FakeErrorHandler extends ErrorInterceptorHandler {
  @override
  void next(DioException err) {}
}

void main() {
  group('AppConfig', () {
    test('loads default API base URL and development environment', () {
      final config = AppConfig.fromEnvironment();
      expect(config.apiBaseUrl, 'http://localhost:8000/api/v1');
      expect(config.environment, 'development');
      expect(config.isDevelopment, isTrue);
    });
  });

  group('ErrorMapper', () {
    DioException responseError(int statusCode, dynamic data) {
      return DioException(
        requestOptions: RequestOptions(path: '/projects'),
        response: Response(
          requestOptions: RequestOptions(path: '/projects'),
          statusCode: statusCode,
          data: data,
        ),
        type: DioExceptionType.badResponse,
      );
    }

    test('maps all expected HTTP status codes into typed failures', () {
      expect(
        ErrorMapper.mapDioException(responseError(400, {'detail': 'Bad'})),
        isA<ValidationFailure>(),
      );
      expect(
        ErrorMapper.mapDioException(responseError(401, {'detail': 'Expired'})),
        isA<UnauthorizedFailure>(),
      );
      expect(
        ErrorMapper.mapDioException(responseError(403, {'detail': 'Denied'})),
        isA<ForbiddenFailure>(),
      );
      expect(
        ErrorMapper.mapDioException(responseError(404, {'detail': 'Missing'})),
        isA<NotFoundFailure>(),
      );
      expect(
        ErrorMapper.mapDioException(responseError(409, {'detail': 'Conflict'})),
        isA<ConflictFailure>(),
      );
      expect(
        ErrorMapper.mapDioException(
          responseError(422, {
            'detail': [
              {'msg': 'Invalid input'},
            ],
          }),
        ),
        isA<ValidationFailure>(),
      );
      expect(
        ErrorMapper.mapDioException(
          responseError(429, {'detail': 'Slow down'}),
        ),
        isA<RateLimitFailure>(),
      );
      expect(
        ErrorMapper.mapDioException(responseError(500, {'detail': 'Boom'})),
        isA<ServerFailure>(),
      );
      expect(
        ErrorMapper.mapDioException(responseError(503, {'detail': 'Down'})),
        isA<ServerFailure>(),
      );
    });

    test('maps connection timeouts and network errors', () {
      expect(
        ErrorMapper.mapDioException(
          DioException(
            requestOptions: RequestOptions(path: '/health'),
            type: DioExceptionType.connectionTimeout,
          ),
        ),
        isA<TimeoutFailure>(),
      );
      expect(
        ErrorMapper.mapDioException(
          DioException(
            requestOptions: RequestOptions(path: '/health'),
            type: DioExceptionType.connectionError,
          ),
        ),
        isA<NetworkFailure>(),
      );
    });
  });

  group('AuthInterceptor', () {
    test(
      'attaches bearer token only to backend requests and clears on 401',
      () {
        final session = AuthSessionManager()
          ..setSession(token: 'jwt_123', expiresInSeconds: 3600);
        var expiredCalled = false;
        final interceptor = AuthInterceptor(
          sessionManager: session,
          apiBaseUrl: 'http://localhost:8000/api/v1',
          onSessionExpired: () => expiredCalled = true,
        );

        final backendOptions = RequestOptions(
          baseUrl: 'http://localhost:8000/api/v1',
          path: '/projects',
        );
        interceptor.onRequest(backendOptions, _FakeRequestHandler());
        expect(backendOptions.headers['Authorization'], 'Bearer jwt_123');

        final externalOptions = RequestOptions(
          path: 'https://external.example.com/data',
        );
        interceptor.onRequest(externalOptions, _FakeRequestHandler());
        expect(externalOptions.headers.containsKey('Authorization'), isFalse);

        interceptor.onError(
          DioException(
            requestOptions: backendOptions,
            response: Response(requestOptions: backendOptions, statusCode: 401),
            type: DioExceptionType.badResponse,
          ),
          _FakeErrorHandler(),
        );
        expect(expiredCalled, isTrue);
        expect(session.hasValidToken, isFalse);
      },
    );
  });
}
