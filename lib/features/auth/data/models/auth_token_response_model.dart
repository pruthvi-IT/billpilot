class AuthTokenResponseModel {
  const AuthTokenResponseModel({
    required this.accessToken,
    required this.tokenType,
    required this.expiresIn,
  });

  factory AuthTokenResponseModel.fromJson(Map<String, dynamic> json) {
    return AuthTokenResponseModel(
      accessToken: json['access_token'] as String,
      tokenType: (json['token_type'] as String?) ?? 'bearer',
      expiresIn: (json['expires_in'] as num).toInt(),
    );
  }

  final String accessToken;
  final String tokenType;
  final int expiresIn;
}
