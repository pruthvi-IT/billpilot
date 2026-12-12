import 'package:equatable/equatable.dart';

import '../../domain/entities/auth_user.dart';

sealed class AuthState extends Equatable {
  const AuthState();

  bool get isAuthenticated => this is AuthAuthenticated;

  @override
  List<Object?> get props => [];
}

final class AuthInitial extends AuthState {
  const AuthInitial();
}

final class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

final class AuthAuthenticating extends AuthState {
  const AuthAuthenticating();
}

final class AuthAuthenticated extends AuthState {
  const AuthAuthenticated(this.user);

  final AuthUser user;

  @override
  List<Object?> get props => [user];
}

final class AuthFailure extends AuthState {
  const AuthFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

final class AuthSessionExpired extends AuthState {
  const AuthSessionExpired({
    this.message = 'Your session has expired. Please sign in again.',
  });

  final String message;

  @override
  List<Object?> get props => [message];
}
