import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// A circular progress ring with a value in the middle.
///
/// Used for the quiz score ("4 / 5", counting up from zero in 600 ms) and
/// for the attendance percentage on the history screen.
class ScoreRing extends StatelessWidget {
  const ScoreRing({
    super.key,
    required this.fraction,
    required this.labelBuilder,
    this.caption,
    this.size = 168,
    this.strokeWidth = 14,
    this.color,
  });

  /// 0.0 to 1.0.
  final double fraction;

  /// Builds the centre text from the animated fraction, so the number can
  /// count up together with the ring.
  final String Function(double animatedFraction) labelBuilder;

  final String? caption;
  final double size;
  final double strokeWidth;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ringColor = color ?? scheme.primary;
    final target = fraction.clamp(0.0, 1.0);
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return Semantics(
      label: caption,
      value: labelBuilder(target),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        // TweenAnimationBuilder animates from 0 to the target the first time
        // and from the old value to the new one afterwards.
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: target),
          duration: reduceMotion ? Duration.zero : AppDurations.score,
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => CustomPaint(
            painter: _ScoreRingPainter(
              fraction: value,
              color: ringColor,
              track: scheme.primaryContainer,
              strokeWidth: strokeWidth,
            ),
            child: Padding(
              padding: EdgeInsets.all(strokeWidth + 8),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        labelBuilder(value),
                        maxLines: 1,
                        style:
                            (size >= 140
                                    ? theme.textTheme.displayMedium
                                    : theme.textTheme.titleLarge)
                                ?.copyWith(fontFeatures: AppTextStyles.tabular),
                      ),
                      if (caption != null)
                        Text(
                          caption!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreRingPainter extends CustomPainter {
  const _ScoreRingPainter({
    required this.fraction,
    required this.color,
    required this.track,
    required this.strokeWidth,
  });

  final double fraction;
  final Color color;
  final Color track;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = track;
    canvas.drawCircle(center, radius, base);
    if (fraction <= 0) return;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2, // start at the top
      2 * math.pi * fraction, // clockwise
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(_ScoreRingPainter old) =>
      old.fraction != fraction ||
      old.color != color ||
      old.track != track ||
      old.strokeWidth != strokeWidth;
}
