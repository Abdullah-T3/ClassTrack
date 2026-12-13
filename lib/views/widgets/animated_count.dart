import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Number that animates from its old value to the new one. Used for the
/// Present / Rejected / Not yet counters on the dashboard.
class AnimatedCount extends StatelessWidget {
  const AnimatedCount({super.key, required this.value, this.style});

  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value.toDouble()),
      duration: AppDurations.fast,
      builder: (context, animated, _) =>
          Text(animated.round().toString(), style: style),
    );
  }
}
