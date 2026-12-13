import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Shows how far the student is from the teacher and whether that is inside
/// the allowed radius.
///
/// IMPLICIT ANIMATION 3: [AnimatedOpacity] keeps the card dimmed (40 %) while
/// the location is loading and fades it to full opacity in 250 ms when the
/// position arrives.
class DistanceCard extends StatelessWidget {
  const DistanceCard({
    super.key,
    required this.loading,
    required this.loadingLabel,
    this.inside,
    this.headline,
    this.detail,
    this.statusLabel,
    this.distance,
    this.radius,
    this.compact = false,
  });

  /// True while the app is still getting the GPS position.
  final bool loading;

  /// "Getting your location…".
  final String loadingLabel;

  /// True = inside the area (green), false = outside (red), null = unknown.
  final bool? inside;

  /// "You are 12 m from the teacher".
  final String? headline;

  /// "Allowed radius 25 m · GPS accuracy ±6 m".
  final String? detail;

  /// "Inside the area" / "Outside the area · 64 m".
  final String? statusLabel;

  /// Used to draw the gauge. Both in metres.
  final double? distance;
  final double? radius;

  /// One-line version used under the quiz header.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;

    final Color edge = loading || inside == null
        ? status.neutral
        : (inside! ? status.success : status.danger);
    final IconData stateIcon = inside == false
        ? Icons.location_off
        : Icons.my_location;

    final Widget content = compact
        ? _compact(context, edge, stateIcon)
        : _full(context, edge, stateIcon);

    return AnimatedOpacity(
      opacity: loading ? 0.4 : 1.0,
      duration: AppDurations.fast,
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: AppRadius.cardBorder,
          border: Border.all(color: status.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }

  Widget _full(BuildContext context, Color edge, IconData stateIcon) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (loading)
                const Padding(
                  padding: EdgeInsets.all(3),
                  child: SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                )
              else
                Icon(stateIcon, color: edge, size: 26),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      loading ? loadingLabel : (headline ?? ''),
                      style: theme.textTheme.titleSmall,
                    ),
                    if (!loading && detail != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        detail!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (!loading && distance != null && radius != null) ...[
            const SizedBox(height: AppSpacing.md),
            _DistanceGauge(distance: distance!, radius: radius!, color: edge),
          ],
          if (!loading && statusLabel != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              statusLabel!,
              style: theme.textTheme.labelLarge?.copyWith(
                color: edge,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _compact(BuildContext context, Color edge, IconData stateIcon) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          if (loading)
            const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Icon(stateIcon, color: edge, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              loading ? loadingLabel : (statusLabel ?? headline ?? ''),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                color: loading ? theme.colorScheme.onSurfaceVariant : edge,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A horizontal bar: the left half is the allowed radius, the dot is the
/// student. The bar covers twice the radius, so the limit sits in the middle.
class _DistanceGauge extends StatelessWidget {
  const _DistanceGauge({
    required this.distance,
    required this.radius,
    required this.color,
  });

  final double distance;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final status = context.statusColors;
    final scheme = Theme.of(context).colorScheme;
    final span = radius <= 0 ? 1.0 : radius * 2;
    final position = (distance / span).clamp(0.0, 1.0);

    return ExcludeSemantics(
      // TweenAnimationBuilder slides the dot to the new position whenever a
      // new GPS reading arrives (an implicit animation: no controller).
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: position),
        duration: AppDurations.button,
        curve: Curves.easeOut,
        builder: (context, value, _) => CustomPaint(
          size: const Size(double.infinity, 22),
          painter: _GaugePainter(
            position: value,
            markerColor: color,
            allowedColor: status.success.withValues(alpha: 0.35),
            outsideColor: status.neutralContainer,
            limitColor: scheme.onSurfaceVariant,
            haloColor: scheme.surface,
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter({
    required this.position,
    required this.markerColor,
    required this.allowedColor,
    required this.outsideColor,
    required this.limitColor,
    required this.haloColor,
  });

  /// 0 = at the teacher, 0.5 = exactly on the limit, 1 = twice the radius.
  final double position;
  final Color markerColor;
  final Color allowedColor;
  final Color outsideColor;
  final Color limitColor;
  final Color haloColor;

  @override
  void paint(Canvas canvas, Size size) {
    const barHeight = 8.0;
    const markerRadius = 7.0;
    final centerY = size.height / 2;
    const corner = Radius.circular(4);

    final bar = Rect.fromLTWH(
      0,
      centerY - barHeight / 2,
      size.width,
      barHeight,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, corner),
      Paint()..color = outsideColor,
    );
    final allowed = Rect.fromLTWH(
      0,
      centerY - barHeight / 2,
      size.width / 2,
      barHeight,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(allowed, corner),
      Paint()..color = allowedColor,
    );

    // The radius limit.
    canvas.drawRect(
      Rect.fromLTWH(size.width / 2 - 1, centerY - 9, 2, 18),
      Paint()..color = limitColor,
    );

    // The student.
    final x = markerRadius + (size.width - 2 * markerRadius) * position;
    final center = Offset(x, centerY);
    canvas.drawCircle(center, markerRadius + 2, Paint()..color = haloColor);
    canvas.drawCircle(center, markerRadius, Paint()..color = markerColor);
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.position != position ||
      old.markerColor != markerColor ||
      old.allowedColor != allowedColor ||
      old.outsideColor != outsideColor ||
      old.limitColor != limitColor ||
      old.haloColor != haloColor;
}
