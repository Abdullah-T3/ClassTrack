import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// A dot for the teacher with a circle around it for the allowed radius.
/// The circle grows and shrinks smoothly as the slider moves
/// ([TweenAnimationBuilder], an implicit animation).
class RadiusDiagram extends StatelessWidget {
  const RadiusDiagram({
    super.key,
    required this.radius,
    required this.maxRadius,
    this.height = 132,
  });

  /// Current radius in metres.
  final double radius;

  /// Largest radius the slider allows; it fills the diagram.
  final double maxRadius;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = context.statusColors;
    final fraction = maxRadius <= 0
        ? 0.0
        : (radius / maxRadius).clamp(0.0, 1.0);
    return ExcludeSemantics(
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: status.neutralContainer.withValues(alpha: 0.6),
          borderRadius: AppRadius.cardBorder,
        ),
        clipBehavior: Clip.antiAlias,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: fraction),
          duration: AppDurations.fast,
          curve: Curves.easeOut,
          builder: (context, value, _) => CustomPaint(
            painter: _RadiusPainter(
              fraction: value,
              fill: scheme.primary.withValues(alpha: 0.16),
              stroke: scheme.primary,
              dot: scheme.primary,
              dotHalo: scheme.surface,
            ),
          ),
        ),
      ),
    );
  }
}

class _RadiusPainter extends CustomPainter {
  const _RadiusPainter({
    required this.fraction,
    required this.fill,
    required this.stroke,
    required this.dot,
    required this.dotHalo,
  });

  /// 0..1: the radius as a share of the largest allowed radius.
  final double fraction;
  final Color fill;
  final Color stroke;
  final Color dot;
  final Color dotHalo;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxPixels = size.shortestSide / 2 - 8;
    // Never smaller than 14 px so the circle stays visible at 10 m.
    final r = 14 + (maxPixels - 14) * fraction;

    canvas.drawCircle(center, r, Paint()..color = fill);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = stroke,
    );
    canvas.drawCircle(center, 8, Paint()..color = dotHalo);
    canvas.drawCircle(center, 6, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_RadiusPainter old) =>
      old.fraction != fraction ||
      old.fill != fill ||
      old.stroke != stroke ||
      old.dot != dot ||
      old.dotHalo != dotHalo;
}
