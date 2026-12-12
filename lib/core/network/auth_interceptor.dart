import 'package:dio/dio.dart';

import '../constants/api_endpoints.dart';
import 'auth_session_manager.dart';

typedef SessionExpiredCallback = void Function();

class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this.sessionManager,
    required this.apiBaseUrl,
    this.onSessionExpired,
  });

  final AuthSessionManager sessionManager;
  final String apiBaseUrl;
  SessionExpiredCallback? onSessionExpired;

  bool _isBackendRequest(RequestOptions options) {
    final baseUri = Uri.tryParse(apiBaseUrl);
    final reqUri = options.uri;
    if (baseUri == null) return false;
    if (!reqUri.hasAuthority) return true;
    return reqUri.scheme == baseUri.scheme &&
        reqUri.host == baseUri.host &&
        reqUri.port == baseUri.port;
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (_isBackendRequest(options)) {
      final token = sessionManager.accessToken;
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final statusCode = err.response?.statusCode;
    final path = err.requestOptions.path;
    final isLoginRequest = path.endsWith(ApiEndpoints.authLogin);

    if (statusCode == 401 &&
        !isLoginRequest &&
        _isBackendRequest(err.requestOptions)) {
      sessionManager.clear();
      onSessionExpired?.call();
    }
    handler.next(err);
  }
}
