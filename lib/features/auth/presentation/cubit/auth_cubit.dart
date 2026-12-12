import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/repositories/auth_repository.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  AuthCubit({required AuthRepository authRepository})
    : _authRepository = authRepository,
      super(const AuthInitial());

  final AuthRepository _authRepository;

  Future<void> checkSession() async {
    if (!_authRepository.hasActiveSession) {
      emit(const AuthUnauthenticated());
      return;
    }

    final result = await _authRepository.getCurrentUser();
    if (result.user != null) {
      emit(AuthAuthenticated(result.user!));
    } else {
      emit(const AuthUnauthenticated());
    }
  }

  Future<void> login({required String email, required String password}) async {
    if (state is AuthAuthenticating) {
      return;
    }

    emit(const AuthAuthenticating());
    final result = await _authRepository.login(
      email: email,
      password: password,
    );

    if (result.user != null) {
      emit(AuthAuthenticated(result.user!));
      return;
    }

    emit(
      AuthFailure(
        result.failure?.message ?? 'Authentication failed. Please try again.',
      ),
    );
  }

  void markSessionExpired() {
    _authRepository.logout();
    if (state is! AuthSessionExpired && state is! AuthUnauthenticated) {
      emit(const AuthSessionExpired());
    }
  }

  void logout() {
    _authRepository.logout();
    emit(const AuthUnauthenticated());
  }
}
