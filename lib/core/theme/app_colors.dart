import 'package:flutter/material.dart';

abstract final class AppColors {
  static const Color primary = Color(0xFF4F46E5);
  static const Color primaryDark = Color(0xFF4338CA);
  static const Color sidebar = Color(0xFF0F172A);
  static const Color sidebarActive = Color(0xFF1E293B);
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color primaryText = Color(0xFF0F172A);
  static const Color secondaryText = Color(0xFF64748B);
  static const Color border = Color(0xFFE2E8F0);
  static const Color success = Color(0xFF15803D);
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color error = Color(0xFFDC2626);
  static const Color errorBg = Color(0xFFFEE2E2);
  static const Color warning = Color(0xFFB45309);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color info = Color(0xFF2563EB);
  static const Color infoBg = Color(0xFFDBEAFE);
  static const Color neutralBg = Color(0xFFF1F5F9);
}

@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.primary,
    required this.sidebar,
    required this.sidebarActive,
    required this.background,
    required this.surface,
    required this.primaryText,
    required this.secondaryText,
    required this.border,
    required this.success,
    required this.successBg,
    required this.error,
    required this.errorBg,
    required this.warning,
    required this.warningBg,
    required this.info,
    required this.infoBg,
    required this.neutralBg,
  });

  final Color primary;
  final Color sidebar;
  final Color sidebarActive;
  final Color background;
  final Color surface;
  final Color primaryText;
  final Color secondaryText;
  final Color border;
  final Color success;
  final Color successBg;
  final Color error;
  final Color errorBg;
  final Color warning;
  final Color warningBg;
  final Color info;
  final Color infoBg;
  final Color neutralBg;

  static const AppPalette light = AppPalette(
    primary: AppColors.primary,
    sidebar: AppColors.sidebar,
    sidebarActive: AppColors.sidebarActive,
    background: AppColors.background,
    surface: AppColors.surface,
    primaryText: AppColors.primaryText,
    secondaryText: AppColors.secondaryText,
    border: AppColors.border,
    success: AppColors.success,
    successBg: AppColors.successBg,
    error: AppColors.error,
    errorBg: AppColors.errorBg,
    warning: AppColors.warning,
    warningBg: AppColors.warningBg,
    info: AppColors.info,
    infoBg: AppColors.infoBg,
    neutralBg: AppColors.neutralBg,
  );

  static const AppPalette dark = AppPalette(
    primary: Color(0xFF6366F1),
    sidebar: Color(0xFF070A12),
    sidebarActive: Color(0xFF172033),
    background: Color(0xFF0B0F19),
    surface: Color(0xFF111827),
    primaryText: Color(0xFFF8FAFC),
    secondaryText: Color(0xFF94A3B8),
    border: Color(0xFF1E293B),
    success: Color(0xFF4ADE80),
    successBg: Color(0x2422C55E),
    error: Color(0xFFF87171),
    errorBg: Color(0x24EF4444),
    warning: Color(0xFFFBBF24),
    warningBg: Color(0x24F59E0B),
    info: Color(0xFF60A5FA),
    infoBg: Color(0x243B82F6),
    neutralBg: Color(0xFF1E293B),
  );

  @override
  AppPalette copyWith({
    Color? primary,
    Color? sidebar,
    Color? sidebarActive,
    Color? background,
    Color? surface,
    Color? primaryText,
    Color? secondaryText,
    Color? border,
    Color? success,
    Color? successBg,
    Color? error,
    Color? errorBg,
    Color? warning,
    Color? warningBg,
    Color? info,
    Color? infoBg,
    Color? neutralBg,
  }) {
    return AppPalette(
      primary: primary ?? this.primary,
      sidebar: sidebar ?? this.sidebar,
      sidebarActive: sidebarActive ?? this.sidebarActive,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      primaryText: primaryText ?? this.primaryText,
      secondaryText: secondaryText ?? this.secondaryText,
      border: border ?? this.border,
      success: success ?? this.success,
      successBg: successBg ?? this.successBg,
      error: error ?? this.error,
      errorBg: errorBg ?? this.errorBg,
      warning: warning ?? this.warning,
      warningBg: warningBg ?? this.warningBg,
      info: info ?? this.info,
      infoBg: infoBg ?? this.infoBg,
      neutralBg: neutralBg ?? this.neutralBg,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      primary: Color.lerp(primary, other.primary, t)!,
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      sidebarActive: Color.lerp(sidebarActive, other.sidebarActive, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      primaryText: Color.lerp(primaryText, other.primaryText, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
      border: Color.lerp(border, other.border, t)!,
      success: Color.lerp(success, other.success, t)!,
      successBg: Color.lerp(successBg, other.successBg, t)!,
      error: Color.lerp(error, other.error, t)!,
      errorBg: Color.lerp(errorBg, other.errorBg, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoBg: Color.lerp(infoBg, other.infoBg, t)!,
      neutralBg: Color.lerp(neutralBg, other.neutralBg, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
