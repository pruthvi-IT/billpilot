import 'package:equatable/equatable.dart';

class AuthUser extends Equatable {
  const AuthUser({
    required this.email,
    required this.name,
    required this.workspace,
    required this.accountType,
  });

  final String email;
  final String name;
  final String workspace;
  final String accountType;

  @override
  List<Object?> get props => [email, name, workspace, accountType];
}
