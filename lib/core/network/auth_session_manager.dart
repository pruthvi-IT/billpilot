class AuthSessionManager {
  String? _accessToken;
  DateTime? _expiresAt;

  String? get accessToken {
    if (_accessToken == null) return null;
    if (_expiresAt != null && DateTime.now().toUtc().isAfter(_expiresAt!)) {
      clear();
      return null;
    }
    return _accessToken;
  }

  bool get hasValidToken => accessToken != null;

  void setSession({required String token, required int expiresInSeconds}) {
    _accessToken = token;
    _expiresAt = DateTime.now().toUtc().add(
      Duration(seconds: expiresInSeconds),
    );
  }

  void clear() {
    _accessToken = null;
    _expiresAt = null;
  }
}
