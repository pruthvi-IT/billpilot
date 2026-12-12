import '../../../../core/errors/failure.dart';
import '../entities/auth_user.dart';

abstract interface class AuthRepository {
  Future<({AuthUser? user, Failure? failure})> login({
    required String email,
    required String password,
  });

  Future<({AuthUser? user, Failure? failure})> getCurrentUser();

  void logout();

  bool get hasActiveSession;
}
