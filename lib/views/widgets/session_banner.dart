import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'countdown_ring.dart';
import 'pulsing_dot.dart';

/// The "Session active" card: pulsing dot, class name, mode, a compact
/// countdown and a chevron. Tapping it opens the session.
class SessionBanner extends StatelessWidget {
  const SessionBanner({
    super.key,
    required this.title,
    required this.className,
    required this.modeLabel,
    required this.expiryTime,
    this.total = const Duration(seconds: 120),
    this.onTap,
    this.onFinished,
  });

  /// "Session active".
  final String title;
  final String className;

  /// "Punch-In" or "Quiz".
  final String modeLabel;
  final DateTime expiryTime;
  final Duration total;
  final VoidCallback? onTap;

  /// Called when the countdown reaches zero.
  final VoidCallback? onFinished;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.primaryContainer,
      borderRadius: AppRadius.cardBorder,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
            child: Row(
              children: [
                PulsingDot(color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      Text(
                        '$className · $modeLabel',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onPrimaryContainer.withValues(
                            alpha: 0.85,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                CountdownRing(
                  expiryTime: expiryTime,
                  total: total,
                  size: CountdownRingSize.pill,
                  onFinished: onFinished,
                ),
                if (onTap != null)
                  Icon(Icons.chevron_right, color: scheme.onPrimaryContainer),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// IMPLICIT ANIMATION 2: shows and hides the [SessionBanner].
///
/// [AnimatedSwitcher] notices that its child changed (from nothing to a
/// banner, or back) and runs the transition by itself for 300 ms: the banner
/// fades in, slides down and pushes the list below it smoothly. No
/// controller is written by hand.
///
/// Pass `banner: null` to hide it.
class SessionBannerSwitcher extends StatelessWidget {
  const SessionBannerSwitcher({
    super.key,
    required this.banner,
    this.bannerId,
    this.padding = const EdgeInsets.only(bottom: AppSpacing.lg),
  });

  final SessionBanner? banner;

  /// Identity of the session (its id). A different id makes the switcher
  /// animate from the old banner to the new one.
  final String? bannerId;

  /// Space around the banner. It is animated away together with the banner.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return AnimatedSwitcher(
      duration: AppDurations.banner,
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.topCenter,
        children: [...previousChildren, ?currentChild],
      ),
      transitionBuilder: (child, animation) {
        final fade = FadeTransition(opacity: animation, child: child);
        if (reduceMotion) return fade;
        return SizeTransition(
          // Grows from the top edge, so the content below slides down.
          sizeFactor: animation,
          axisAlignment: -1,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.25),
              end: Offset.zero,
            ).animate(animation),
            child: fade,
          ),
        );
      },
      child: banner == null
          ? const SizedBox(key: ValueKey('no-session'), width: double.infinity)
          : Padding(
              key: ValueKey('session-${bannerId ?? banner!.className}'),
              padding: padding,
              child: banner,
            ),
    );
  }
}
