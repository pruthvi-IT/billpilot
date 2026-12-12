import 'package:billpilot/core/theme/app_colors.dart';
import 'package:billpilot/core/theme/app_theme.dart';
import 'package:billpilot/core/theme/theme_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ThemeCubit and AppTheme', () {
    test('ThemeCubit toggles between light and dark modes', () {
      final cubit = ThemeCubit();
      addTearDown(cubit.close);

      expect(cubit.state, ThemeMode.light);

      cubit.toggleTheme();
      expect(cubit.state, ThemeMode.dark);

      cubit.toggleTheme();
      expect(cubit.state, ThemeMode.light);
    });

    test('AppTheme.light and AppTheme.dark expose AppPalette extension', () {
      final lightPalette = AppTheme.light.extension<AppPalette>();
      final darkPalette = AppTheme.dark.extension<AppPalette>();

      expect(lightPalette, isNotNull);
      expect(darkPalette, isNotNull);
      expect(lightPalette!.background, isNot(equals(darkPalette!.background)));
      expect(darkPalette.background, const Color(0xFF0B0F19));
      expect(darkPalette.surface, const Color(0xFF111827));
    });
  });
}
