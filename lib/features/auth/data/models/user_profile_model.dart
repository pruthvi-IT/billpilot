import '../../domain/entities/auth_user.dart';

class UserProfileModel extends AuthUser {
  const UserProfileModel({
    required super.email,
    required super.name,
    required super.workspace,
    required super.accountType,
  });

  factory UserProfileModel.fromJson(Map<String, dynamic> json) {
    return UserProfileModel(
      email: json['email'] as String,
      name: json['name'] as String,
      workspace: json['workspace'] as String,
      accountType: json['account_type'] as String,
    );
  }
}
