import 'package:flutter/widgets.dart';

/// Spacing, radius and size constants (8 dp grid) from the design system.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Horizontal padding of every screen.
  static const double screen = 20;

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: screen,
  );
  static const EdgeInsets cardPadding = EdgeInsets.all(lg);
}

abstract final class AppRadius {
  static const double card = 22;
  static const double button = 18;
  static const double field = 16;
  static const double sheet = 28;
  static const double chip = 999;

  static const BorderRadius cardBorder = BorderRadius.all(
    Radius.circular(card),
  );
  static const BorderRadius buttonBorder = BorderRadius.all(
    Radius.circular(button),
  );
}

abstract final class AppSizes {
  /// Minimum touch target (accessibility).
  static const double touchTarget = 48;

  /// Height of primary and outlined buttons.
  static const double buttonHeight = 56;

  /// Countdown ring diameters.
  static const double ringLarge = 220;
  static const double ringMedium = 96;
}

/// Durations used by the implicit animations, so they stay consistent.
abstract final class AppDurations {
  static const Duration fast = Duration(milliseconds: 250);
  static const Duration banner = Duration(milliseconds: 300);
  static const Duration button = Duration(milliseconds: 400);
  static const Duration score = Duration(milliseconds: 600);
}
