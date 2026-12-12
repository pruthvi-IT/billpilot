import 'dart:async';

import 'package:billpilot/core/errors/failure.dart';
import 'package:billpilot/core/network/auth_session_manager.dart';
import 'package:billpilot/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:billpilot/features/auth/data/models/auth_token_response_model.dart';
import 'package:billpilot/features/auth/data/models/login_request_model.dart';
import 'package:billpilot/features/auth/data/models/user_profile_model.dart';
import 'package:billpilot/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:billpilot/features/auth/domain/entities/auth_user.dart';
import 'package:billpilot/features/auth/domain/repositories/auth_repository.dart';
import 'package:billpilot/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:billpilot/features/auth/presentation/cubit/auth_state.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRemoteDataSource extends Mock implements AuthRemoteDataSource {}

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  const demoUser = AuthUser(
    email: 'engineering@clouddesk.dev',
    name: 'CloudDesk Engineering',
    workspace: 'CloudDesk',
    accountType: 'demo',
  );

  setUpAll(() {
    registerFallbackValue(
      const LoginRequestModel(
        email: 'engineering@clouddesk.dev',
        password: 'password',
      ),
    );
    registerFallbackValue(
      const UserProfileModel(
        email: 'engineering@clouddesk.dev',
        name: 'CloudDesk Engineering',
        workspace: 'CloudDesk',
        accountType: 'demo',
      ),
    );
  });

  group('AuthRepositoryImpl', () {
    late MockAuthRemoteDataSource remote;
    late AuthSessionManager sessionManager;
    late AuthRepositoryImpl repository;

    setUp(() {
      remote = MockAuthRemoteDataSource();
      sessionManager = AuthSessionManager();
      repository = AuthRepositoryImpl(
        remoteDataSource: remote,
        sessionManager: sessionManager,
      );
    });

    test('login stores token in memory and returns user profile', () async {
      when(() => remote.login(any())).thenAnswer(
        (_) async => const AuthTokenResponseModel(
          accessToken: 'jwt_abc',
          tokenType: 'bearer',
          expiresIn: 3600,
        ),
      );
      when(() => remote.getCurrentUser()).thenAnswer(
        (_) async => const UserProfileModel(
          email: 'engineering@clouddesk.dev',
          name: 'CloudDesk Engineering',
          workspace: 'CloudDesk',
          accountType: 'demo',
        ),
      );

      final result = await repository.login(
        email: 'engineering@clouddesk.dev',
        password: 'password',
      );

      expect(result.failure, isNull);
      expect(result.user?.email, demoUser.email);
      expect(result.user?.workspace, demoUser.workspace);
      expect(sessionManager.hasValidToken, isTrue);

      repository.logout();
      expect(sessionManager.hasValidToken, isFalse);
    });

    test('login clears session and maps 401 DioException', () async {
      when(() => remote.login(any())).thenThrow(
        DioException(
          requestOptions: RequestOptions(path: '/auth/login'),
          response: Response(
            requestOptions: RequestOptions(path: '/auth/login'),
            statusCode: 401,
            data: {'detail': 'Invalid email or password.'},
          ),
          type: DioExceptionType.badResponse,
        ),
      );

      final result = await repository.login(
        email: 'engineering@clouddesk.dev',
        password: 'wrong',
      );

      expect(result.user, isNull);
      expect(result.failure, isA<UnauthorizedFailure>());
      expect(sessionManager.hasValidToken, isFalse);
    });
  });

  group('AuthCubit', () {
    late MockAuthRepository repo;

    setUp(() {
      repo = MockAuthRepository();
    });

    blocTest<AuthCubit, AuthState>(
      'emits [AuthAuthenticating, AuthAuthenticated] on successful login',
      build: () {
        when(
          () => repo.login(
            email: 'engineering@clouddesk.dev',
            password: 'secret',
          ),
        ).thenAnswer((_) async => (user: demoUser, failure: null));
        return AuthCubit(authRepository: repo);
      },
      act: (cubit) =>
          cubit.login(email: 'engineering@clouddesk.dev', password: 'secret'),
      expect: () => const [AuthAuthenticating(), AuthAuthenticated(demoUser)],
    );

    blocTest<AuthCubit, AuthState>(
      'emits [AuthAuthenticating, AuthFailure] on failed login',
      build: () {
        when(
          () =>
              repo.login(email: 'engineering@clouddesk.dev', password: 'wrong'),
        ).thenAnswer(
          (_) async => (
            user: null,
            failure: const UnauthorizedFailure(message: 'Invalid credentials.'),
          ),
        );
        return AuthCubit(authRepository: repo);
      },
      act: (cubit) =>
          cubit.login(email: 'engineering@clouddesk.dev', password: 'wrong'),
      expect: () => const [
        AuthAuthenticating(),
        AuthFailure('Invalid credentials.'),
      ],
    );

    blocTest<AuthCubit, AuthState>(
      'emits AuthSessionExpired on markSessionExpired and AuthUnauthenticated on logout',
      build: () => AuthCubit(authRepository: repo),
      seed: () => const AuthAuthenticated(demoUser),
      act: (cubit) {
        cubit.markSessionExpired();
        cubit.logout();
      },
      expect: () => const [AuthSessionExpired(), AuthUnauthenticated()],
      verify: (_) {
        verify(() => repo.logout()).called(2);
      },
    );

    test('prevents duplicate login submissions while authenticating', () async {
      final completer = Completer<({AuthUser? user, Failure? failure})>();
      when(
        () =>
            repo.login(email: 'engineering@clouddesk.dev', password: 'secret'),
      ).thenAnswer((_) => completer.future);

      final cubit = AuthCubit(authRepository: repo);
      final first = cubit.login(
        email: 'engineering@clouddesk.dev',
        password: 'secret',
      );
      final second = cubit.login(
        email: 'engineering@clouddesk.dev',
        password: 'secret',
      );

      completer.complete((user: demoUser, failure: null));
      await Future.wait([first, second]);

      verify(
        () =>
            repo.login(email: 'engineering@clouddesk.dev', password: 'secret'),
      ).called(1);
      await cubit.close();
    });
  });
}
