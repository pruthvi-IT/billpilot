final Map<String, String> _memoryStorage = <String, String>{};

String? readSessionValue(String key) => _memoryStorage[key];

void writeSessionValue(String key, String value) {
  _memoryStorage[key] = value;
}

void removeSessionValue(String key) {
  _memoryStorage.remove(key);
}
