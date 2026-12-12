import 'dart:js_interop';

@JS('window.sessionStorage.getItem')
external String? _getItem(String key);

@JS('window.sessionStorage.setItem')
external void _setItem(String key, String value);

@JS('window.sessionStorage.removeItem')
external void _removeItem(String key);

String? readSessionValue(String key) => _getItem(key);

void writeSessionValue(String key, String value) {
  _setItem(key, value);
}

void removeSessionValue(String key) {
  _removeItem(key);
}
