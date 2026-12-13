import 'package:flutter/material.dart';

/// Raw colour values of the ClassTrack design system.
///
/// Widgets should not read these directly. They read `Theme.of(context)
/// .colorScheme` for brand colours and `context.statusColors` (see
/// [AppStatusColors]) for present / rejected / warning colours, so the same
/// widget works in the light and the dark theme.
abstract final class AppColors {
  // ---- Brand ----
  /// The one accent: warm yellow. Always carries [ink] text on top.
  static const accent = Color(0xFFF7C948);

  /// Near-black used for text on yellow, green and red fills.
  static const ink = Color(0xFF16171B);

  // ---- Light theme ----
  // Yellow is too pale for text on white, so links and rings use a deep
  // gold; filled buttons still use [accent].
  static const primary = Color(0xFF8A6100);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFFFDF3D0);
  static const onPrimaryContainer = Color(0xFF5C4100);

  static const success = Color(0xFF15803D);
  static const successContainer = Color(0xFFDCFCE7);

  static const error = Color(0xFFC62828);
  static const errorContainer = Color(0xFFFDE7E7);

  static const warningText = Color(0xFFB45309);
  static const warningFill = Color(0xFFF59E0B);
  static const warningContainer = Color(0xFFFEF3C7);

  static const neutral = Color(0xFF6B7280);
  static const neutralContainer = Color(0xFFEFEFEC);

  static const background = Color(0xFFF6F6F4);
  static const surface = Color(0xFFFFFFFF);
  static const outline = Color(0xFFE4E4E0);
  static const text = Color(0xFF16171B);

  // ---- Dark theme (the main look: charcoal cards, yellow accent) ----
  static const darkPrimary = accent;
  static const darkOnPrimary = ink;
  static const darkPrimaryContainer = Color(0xFF3A3324);
  static const darkOnPrimaryContainer = accent;

  static const darkSuccess = Color(0xFF4ADE80);
  static const darkSuccessContainer = Color(0xFF1C3326);

  static const darkError = Color(0xFFF87171);
  static const darkErrorContainer = Color(0xFF3A2224);

  static const darkWarningText = Color(0xFFFBBF24);
  static const darkWarningContainer = Color(0xFF3A321C);

  static const darkNeutral = Color(0xFFA0A3AD);
  static const darkNeutralContainer = Color(0xFF2C2F36);

  static const darkBackground = ink;
  static const darkSurface = Color(0xFF23252B);
  static const darkOutline = Color(0xFF2E3138);
  static const darkText = Color(0xFFF5F5F7);
}

/// Status colours that are not part of Material's [ColorScheme].
///
/// Registered on [ThemeData.extensions], so every widget can read the right
/// value for the current theme with `context.statusColors`.
@immutable
class AppStatusColors extends ThemeExtension<AppStatusColors> {
  const AppStatusColors({
    required this.success,
    required this.successContainer,
    required this.danger,
    required this.dangerContainer,
    required this.warning,
    required this.warningFill,
    required this.warningContainer,
    required this.neutral,
    required this.neutralContainer,
    required this.outline,
    required this.fillPrimary,
    required this.fillSuccess,
    required this.fillDanger,
    required this.fillDisabled,
    required this.onFill,
  });

  /// Text and icon colour for "present / accepted / inside the area".
  final Color success;
  final Color successContainer;

  /// Text and icon colour for "rejected / expired / outside the area".
  final Color danger;
  final Color dangerContainer;

  /// Text colour for warnings (last 30 s, weak GPS).
  final Color warning;

  /// Solid amber used for the countdown ring and the offline strip.
  final Color warningFill;
  final Color warningContainer;

  /// "Absent / disabled / secondary" grey.
  final Color neutral;
  final Color neutralContainer;

  /// Card borders and dividers.
  final Color outline;

  /// Solid fills for large buttons. [onFill] (near-black ink) is readable on
  /// all of them in both themes.
  final Color fillPrimary;
  final Color fillSuccess;
  final Color fillDanger;
  final Color fillDisabled;
  final Color onFill;

  static const light = AppStatusColors(
    success: AppColors.success,
    successContainer: AppColors.successContainer,
    danger: AppColors.error,
    dangerContainer: AppColors.errorContainer,
    warning: AppColors.warningText,
    warningFill: AppColors.warningFill,
    warningContainer: AppColors.warningContainer,
    neutral: AppColors.neutral,
    neutralContainer: AppColors.neutralContainer,
    outline: AppColors.outline,
    fillPrimary: AppColors.accent,
    fillSuccess: Color(0xFF22C55E),
    fillDanger: Color(0xFFEF4444),
    fillDisabled: Color(0xFFD1D5DB),
    onFill: AppColors.ink,
  );

  static const dark = AppStatusColors(
    success: AppColors.darkSuccess,
    successContainer: AppColors.darkSuccessContainer,
    danger: AppColors.darkError,
    dangerContainer: AppColors.darkErrorContainer,
    warning: AppColors.darkWarningText,
    warningFill: AppColors.warningFill,
    warningContainer: AppColors.darkWarningContainer,
    neutral: AppColors.darkNeutral,
    neutralContainer: AppColors.darkNeutralContainer,
    outline: AppColors.darkOutline,
    fillPrimary: AppColors.accent,
    fillSuccess: AppColors.darkSuccess,
    fillDanger: AppColors.darkError,
    fillDisabled: Color(0xFF7A7E88),
    onFill: AppColors.ink,
  );

  @override
  AppStatusColors copyWith({
    Color? success,
    Color? successContainer,
    Color? danger,
    Color? dangerContainer,
    Color? warning,
    Color? warningFill,
    Color? warningContainer,
    Color? neutral,
    Color? neutralContainer,
    Color? outline,
    Color? fillPrimary,
    Color? fillSuccess,
    Color? fillDanger,
    Color? fillDisabled,
    Color? onFill,
  }) {
    return AppStatusColors(
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      danger: danger ?? this.danger,
      dangerContainer: dangerContainer ?? this.dangerContainer,
      warning: warning ?? this.warning,
      warningFill: warningFill ?? this.warningFill,
      warningContainer: warningContainer ?? this.warningContainer,
      neutral: neutral ?? this.neutral,
      neutralContainer: neutralContainer ?? this.neutralContainer,
      outline: outline ?? this.outline,
      fillPrimary: fillPrimary ?? this.fillPrimary,
      fillSuccess: fillSuccess ?? this.fillSuccess,
      fillDanger: fillDanger ?? this.fillDanger,
      fillDisabled: fillDisabled ?? this.fillDisabled,
      onFill: onFill ?? this.onFill,
    );
  }

  @override
  AppStatusColors lerp(ThemeExtension<AppStatusColors>? other, double t) {
    if (other is! AppStatusColors) return this;
    return AppStatusColors(
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerContainer: Color.lerp(dangerContainer, other.dangerContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningFill: Color.lerp(warningFill, other.warningFill, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
      neutralContainer: Color.lerp(
        neutralContainer,
        other.neutralContainer,
        t,
      )!,
      outline: Color.lerp(outline, other.outline, t)!,
      fillPrimary: Color.lerp(fillPrimary, other.fillPrimary, t)!,
      fillSuccess: Color.lerp(fillSuccess, other.fillSuccess, t)!,
      fillDanger: Color.lerp(fillDanger, other.fillDanger, t)!,
      fillDisabled: Color.lerp(fillDisabled, other.fillDisabled, t)!,
      onFill: Color.lerp(onFill, other.onFill, t)!,
    );
  }
}

/// Shortcut: `context.statusColors.success`.
extension AppStatusColorsX on BuildContext {
  AppStatusColors get statusColors =>
      Theme.of(this).extension<AppStatusColors>() ?? AppStatusColors.light;
}
