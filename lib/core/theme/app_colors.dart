import 'package:flutter/material.dart';

/// Semantic color palette for Connecting Neighbors.
///
/// Inspired by calm, high-contrast Apple HIG surfaces paired with a refined
/// emerald-teal brand accent.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.surfaceElevated,
    required this.foreground,
    required this.secondaryText,
    required this.mutedText,
    required this.border,
    required this.borderStrong,
    required this.primary,
    required this.primaryHover,
    required this.primarySoft,
    required this.onPrimary,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
    required this.navBar,
    required this.overlay,
  });

  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color surfaceElevated;
  final Color foreground;
  final Color secondaryText;
  final Color mutedText;
  final Color border;
  final Color borderStrong;
  final Color primary;
  final Color primaryHover;
  final Color primarySoft;
  final Color onPrimary;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color info;
  final Color infoSoft;
  final Color navBar;
  final Color overlay;

  static const AppColors light = AppColors(
    background: Color(0xFFF3F6F6),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFEBF0F0),
    surfaceElevated: Color(0xFFFFFFFF),
    foreground: Color(0xFF0E1B1A),
    secondaryText: Color(0xFF3E5250),
    mutedText: Color(0xFF627573),
    border: Color(0xFFDCE4E3),
    borderStrong: Color(0xFFBFCBC9),
    primary: Color(0xFF006C66),
    primaryHover: Color(0xFF005550),
    primarySoft: Color(0xFFE2F3F0),
    onPrimary: Color(0xFFFFFFFF),
    success: Color(0xFF15803D),
    successSoft: Color(0xFFDCFCE7),
    warning: Color(0xFFB45309),
    warningSoft: Color(0xFFFEF3C7),
    danger: Color(0xFFDC2626),
    dangerSoft: Color(0xFFFEE2E2),
    info: Color(0xFF1D4ED8),
    infoSoft: Color(0xFFDBEAFE),
    navBar: Color(0xFFFFFFFF),
    overlay: Color(0x660E1B1A),
  );

  static const AppColors dark = AppColors(
    background: Color(0xFF0B1212),
    surface: Color(0xFF121C1C),
    surfaceMuted: Color(0xFF1A2727),
    surfaceElevated: Color(0xFF172323),
    foreground: Color(0xFFEDF5F4),
    secondaryText: Color(0xFFB7CBC8),
    mutedText: Color(0xFF849C99),
    border: Color(0xFF223231),
    borderStrong: Color(0xFF314644),
    primary: Color(0xFF4FD1B8),
    primaryHover: Color(0xFF74E3CD),
    primarySoft: Color(0xFF0F2D2A),
    onPrimary: Color(0xFF032623),
    success: Color(0xFF4ADE80),
    successSoft: Color(0xFF0E291A),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF2D210B),
    danger: Color(0xFFF87171),
    dangerSoft: Color(0xFF2E1416),
    info: Color(0xFF60A5FA),
    infoSoft: Color(0xFF11203A),
    navBar: Color(0xFF141F1F),
    overlay: Color(0x99000000),
  );

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? surfaceElevated,
    Color? foreground,
    Color? secondaryText,
    Color? mutedText,
    Color? border,
    Color? borderStrong,
    Color? primary,
    Color? primaryHover,
    Color? primarySoft,
    Color? onPrimary,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
    Color? info,
    Color? infoSoft,
    Color? navBar,
    Color? overlay,
  }) {
    return AppColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      foreground: foreground ?? this.foreground,
      secondaryText: secondaryText ?? this.secondaryText,
      mutedText: mutedText ?? this.mutedText,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimary: onPrimary ?? this.onPrimary,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      navBar: navBar ?? this.navBar,
      overlay: overlay ?? this.overlay,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      foreground: Color.lerp(foreground, other.foreground, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryHover: Color.lerp(primaryHover, other.primaryHover, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t)!,
      navBar: Color.lerp(navBar, other.navBar, t)!,
      overlay: Color.lerp(overlay, other.overlay, t)!,
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AppColors.dark
          : AppColors.light);
}

