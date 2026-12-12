import 'session_storage_stub.dart'
    if (dart.library.js_interop) 'session_storage_web.dart'
    as storage;

class AuthSessionManager {
  static const String _tokenKey = 'billpilot_access_token';
  static const String _expiresAtKey = 'billpilot_token_expires_at';

  String? _accessToken;
  DateTime? _expiresAt;

  void _hydrateIfNeeded() {
    if (_accessToken != null) {
      return;
    }
    final storedToken = storage.readSessionValue(_tokenKey);
    if (storedToken == null || storedToken.isEmpty) {
      return;
    }
    final storedExpiry = storage.readSessionValue(_expiresAtKey);
    _accessToken = storedToken;
    _expiresAt = storedExpiry != null ? DateTime.tryParse(storedExpiry) : null;
  }

  String? get accessToken {
    _hydrateIfNeeded();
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
    storage.writeSessionValue(_tokenKey, token);
    storage.writeSessionValue(_expiresAtKey, _expiresAt!.toIso8601String());
  }

  void clear() {
    _accessToken = null;
    _expiresAt = null;
    storage.removeSessionValue(_tokenKey);
    storage.removeSessionValue(_expiresAtKey);
  }
}
