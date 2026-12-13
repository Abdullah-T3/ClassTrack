import 'package:flutter/material.dart';

/// Type scale of the design system (Roboto, the Android default font).
abstract final class AppTextStyles {
  /// Tabular figures give every digit the same width, so a ticking timer
  /// such as 1:47 -> 1:46 does not jump sideways.
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  /// 48/56 bold: the countdown digits in the large ring.
  static const TextStyle countdown = TextStyle(
    fontSize: 48,
    height: 56 / 48,
    fontWeight: FontWeight.w700,
    fontFeatures: tabular,
    letterSpacing: -0.5,
  );

  /// Countdown digits in the medium (96 dp) ring.
  static const TextStyle countdownMedium = TextStyle(
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w700,
    fontFeatures: tabular,
  );

  /// Countdown digits in the compact pill.
  static const TextStyle countdownPill = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w700,
    fontFeatures: tabular,
  );

  /// Join codes: monospace with wide spacing so characters are easy to copy.
  static const TextStyle code = TextStyle(
    fontFamily: 'monospace',
    fontWeight: FontWeight.w700,
    letterSpacing: 4,
    fontFeatures: tabular,
  );

  /// Label on the 56 dp buttons.
  static const TextStyle button = TextStyle(
    fontSize: 16,
    height: 20 / 16,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  );

  static TextTheme textTheme(Color text, Color secondary) {
    return TextTheme(
      displayLarge: countdown.copyWith(color: text),
      displayMedium: TextStyle(
        fontSize: 40,
        height: 48 / 40,
        letterSpacing: -0.8,
        fontWeight: FontWeight.w700,
        color: text,
        fontFeatures: tabular,
      ),
      displaySmall: TextStyle(
        fontSize: 32,
        height: 40 / 32,
        letterSpacing: -0.6,
        fontWeight: FontWeight.w700,
        color: text,
        fontFeatures: tabular,
      ),
      // Screen titles.
      headlineSmall: TextStyle(
        fontSize: 24,
        height: 32 / 24,
        letterSpacing: -0.4,
        fontWeight: FontWeight.w600,
        color: text,
      ),
      // App bar titles.
      titleLarge: TextStyle(
        fontSize: 20,
        height: 28 / 20,
        letterSpacing: -0.3,
        fontWeight: FontWeight.w600,
        color: text,
      ),
      // Card titles.
      titleMedium: TextStyle(
        fontSize: 18,
        height: 24 / 18,
        letterSpacing: -0.2,
        fontWeight: FontWeight.w600,
        color: text,
      ),
      titleSmall: TextStyle(
        fontSize: 16,
        height: 24 / 16,
        letterSpacing: -0.1,
        fontWeight: FontWeight.w600,
        color: text,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        height: 24 / 16,
        letterSpacing: 0.0,
        fontWeight: FontWeight.w400,
        color: text,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 20 / 14,
        letterSpacing: 0.0,
        fontWeight: FontWeight.w400,
        color: text,
      ),
      // Captions and helper text.
      bodySmall: TextStyle(
        fontSize: 12,
        height: 16 / 12,
        letterSpacing: 0.1,
        fontWeight: FontWeight.w400,
        color: secondary,
      ),
      // Buttons and chips.
      labelLarge: TextStyle(
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w500,
        color: text,
        letterSpacing: 0.1,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w600,
        color: text,
        letterSpacing: 0.2,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        height: 16 / 11,
        fontWeight: FontWeight.w600,
        color: secondary,
        letterSpacing: 0.4,
      ),
    );
  }
}
