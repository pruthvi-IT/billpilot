import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../network/session_storage_stub.dart'
    if (dart.library.js_interop) '../network/session_storage_web.dart'
    as storage;

class ThemeCubit extends Cubit<ThemeMode> {
  ThemeCubit() : super(_loadInitialTheme());

  static const String _storageKey = 'billpilot_theme_mode';

  static ThemeMode _loadInitialTheme() {
    final saved = storage.readSessionValue(_storageKey);
    return switch (saved) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => ThemeMode.light,
    };
  }

  void toggleTheme() {
    final next = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    storage.writeSessionValue(
      _storageKey,
      next == ThemeMode.dark ? 'dark' : 'light',
    );
    emit(next);
  }
}
