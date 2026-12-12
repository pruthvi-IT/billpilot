import 'package:dio/dio.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/network/auth_session_manager.dart';
import '../../../../core/network/error_mapper.dart';
import '../../domain/entities/auth_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';
import '../models/login_request_model.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl({
    required AuthRemoteDataSource remoteDataSource,
    required AuthSessionManager sessionManager,
  }) : _remoteDataSource = remoteDataSource,
       _sessionManager = sessionManager;

  final AuthRemoteDataSource _remoteDataSource;
  final AuthSessionManager _sessionManager;

  @override
  bool get hasActiveSession => _sessionManager.hasValidToken;

  @override
  Future<({AuthUser? user, Failure? failure})> login({
    required String email,
    required String password,
  }) async {
    try {
      final tokenResponse = await _remoteDataSource.login(
        LoginRequestModel(email: email, password: password),
      );
      _sessionManager.setSession(
        token: tokenResponse.accessToken,
        expiresInSeconds: tokenResponse.expiresIn,
      );
      final user = await _remoteDataSource.getCurrentUser();
      return (user: user, failure: null);
    } on DioException catch (e) {
      _sessionManager.clear();
      return (user: null, failure: ErrorMapper.mapDioException(e));
    } catch (_) {
      _sessionManager.clear();
      return (
        user: null,
        failure: const UnknownFailure(
          message: 'Unexpected error occurred during authentication.',
        ),
      );
    }
  }

  @override
  Future<({AuthUser? user, Failure? failure})> getCurrentUser() async {
    if (!hasActiveSession) {
      return (
        user: null,
        failure: const UnauthorizedFailure(
          message: 'No active authentication session.',
        ),
      );
    }
    try {
      final user = await _remoteDataSource.getCurrentUser();
      return (user: user, failure: null);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        _sessionManager.clear();
      }
      return (user: null, failure: ErrorMapper.mapDioException(e));
    } catch (_) {
      return (
        user: null,
        failure: const UnknownFailure(
          message: 'Failed to retrieve user profile.',
        ),
      );
    }
  }

  @override
  void logout() {
    _sessionManager.clear();
  }
}
