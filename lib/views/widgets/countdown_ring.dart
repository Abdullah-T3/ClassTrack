import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../services/server_clock.dart';
import 'formatters.dart';

/// When the countdown changes colour. Shared by the ring and by screens
/// that tint other parts of the UI with the same urgency (the quiz header).
abstract final class CountdownThresholds {
  /// Amber from this many seconds left.
  static const int warningSeconds = 30;

  /// Red from this many seconds left.
  static const int dangerSeconds = 10;
}

/// The three looks of the countdown.
enum CountdownRingSize {
  /// 220 dp ring with large digits (punch-in screen, teacher dashboard).
  large,

  /// 96 dp ring (cards, quiz header).
  medium,

  /// Compact pill with a tiny ring and digits (app bars, banners).
  pill,
}

/// EXPLICIT ANIMATION 1: the session countdown ring.
///
/// An [AnimationController] runs for the length of the session and a
/// `Tween<double>(begin: 120, end: 0)` turns the controller's 0..1 progress
/// into "seconds left". A [CustomPainter] draws the arc from that value, so
/// the ring shrinks smoothly on every frame (target 60 fps).
///
/// Performance notes (NFR1):
/// * the painter listens to the animation directly (`super(repaint: ...)`),
///   so a new frame only repaints the arc and does not rebuild any widget;
/// * the digits are rebuilt once per second, not once per frame;
/// * a [RepaintBoundary] keeps the repaint from spreading to the screen.
class CountdownRing extends StatefulWidget {
  const CountdownRing({
    super.key,
    required this.expiryTime,
    this.total = const Duration(seconds: 120),
    this.size = CountdownRingSize.large,
    this.caption,
    this.onFinished,
    this.clock,
  });

  /// The moment the session closes.
  final DateTime expiryTime;

  /// Full length of the session. The ring is full when this much is left.
  final Duration total;

  final CountdownRingSize size;

  /// Small text under the digits of the large ring, for example "remaining".
  final String? caption;

  /// Called once when the countdown reaches zero.
  final VoidCallback? onFinished;

  /// Clock used to read "now". Tests can pass a fixed clock.
  final DateTime Function()? clock;

  @override
  State<CountdownRing> createState() => _CountdownRingState();
}

class _CountdownRingState extends State<CountdownRing>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // SingleTickerProviderStateMixin makes this State a TickerProvider, which is
  // what `vsync: this` needs. The ticker fires once per screen refresh and
  // stops while the widget is not visible, which saves battery.
  late final AnimationController _controller;

  /// Seconds left as a smooth decimal number: 120.0 -> 0.0.
  late Animation<double> _secondsLeft;

  /// Seconds left as a whole number. Only changes once per second, so the
  /// text that listens to it is rebuilt once per second.
  final ValueNotifier<int> _wholeSeconds = ValueNotifier<int>(0);

  bool _finishedNotified = false;

  double get _totalSeconds => widget.total.inMilliseconds / 1000;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.total);
    _buildTween();
    _controller
      ..addListener(_onTick)
      ..addStatusListener(_onStatus);
    WidgetsBinding.instance.addObserver(this);
    _syncToClock();
  }

  /// Tween: maps the controller's progress (0 -> 1) to seconds (120 -> 0).
  void _buildTween() {
    _secondsLeft = Tween<double>(
      begin: _totalSeconds,
      end: 0,
    ).animate(_controller);
  }

  /// The app's [ServerClock], when one is provided above this widget.
  ServerClock? get _serverClock => context.read<ServerClock?>();

  /// Starts the animation from the time that has already passed, so a student
  /// who opens the screen 40 s late sees 1:20 and not a full ring.
  void _syncToClock() {
    // The app-wide server clock, so the ring agrees with what the server
    // accepts even when the phone's clock is wrong.
    final now = (widget.clock ?? _serverClock?.now ?? DateTime.now)();
    final remainingMs = widget.expiryTime.difference(now).inMilliseconds;
    final totalMs = widget.total.inMilliseconds;
    final elapsedFraction = totalMs <= 0
        ? 1.0
        : (1 - remainingMs / totalMs).clamp(0.0, 1.0);

    if (elapsedFraction >= 1.0) {
      _controller.value = 1.0; // already expired: empty ring
      _onStatus(AnimationStatus.completed);
    } else {
      // forward(from: x) plays the remaining (1 - x) part of the duration.
      _controller.forward(from: elapsedFraction);
    }
    _onTick();
  }

  void _onTick() {
    // ceil(): 119.2 s is shown as 2:00 and 0:00 appears only at the very end.
    _wholeSeconds.value = _secondsLeft.value.ceil();
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _finishedNotified) return;
    _finishedNotified = true;
    // Wait for the end of the frame: the parent may call setState in
    // onFinished, which is not allowed while widgets are being built.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) widget.onFinished?.call();
      })
      ..ensureVisualUpdate();
  }

  @override
  void didUpdateWidget(CountdownRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expiryTime != widget.expiryTime ||
        oldWidget.total != widget.total) {
      _controller.duration = widget.total;
      _buildTween();
      _finishedNotified = false;
      _syncToClock();
    }
  }

  /// Tickers pause while the app is in the background. When the user comes
  /// back, jump to the real remaining time.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_finishedNotified) {
      _syncToClock();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Always dispose the controller, otherwise its ticker keeps running
    // after the screen is closed (a memory leak and an error in debug mode).
    _controller.dispose();
    _wholeSeconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = context.statusColors;
    final palette = _RingPalette(
      normal: scheme.primary,
      warning: status.warningFill,
      danger: status.fillDanger,
      track: scheme.primaryContainer,
    );

    final Widget ring = switch (widget.size) {
      CountdownRingSize.large => _buildRing(
        context,
        palette,
        diameter: AppSizes.ringLarge,
        stroke: 14,
        digits: AppTextStyles.countdown,
      ),
      CountdownRingSize.medium => _buildRing(
        context,
        palette,
        diameter: AppSizes.ringMedium,
        stroke: 8,
        digits: AppTextStyles.countdownMedium,
      ),
      CountdownRingSize.pill => _buildPill(context, palette),
    };

    return ValueListenableBuilder<int>(
      valueListenable: _wholeSeconds,
      builder: (context, seconds, child) => Semantics(
        label: 'Time remaining',
        value: formatCountdown(seconds),
        excludeSemantics: true,
        child: child,
      ),
      // RepaintBoundary: the 60 fps repaint stays inside this widget.
      child: RepaintBoundary(child: ring),
    );
  }

  Widget _buildRing(
    BuildContext context,
    _RingPalette palette, {
    required double diameter,
    required double stroke,
    required TextStyle digits,
  }) {
    final theme = Theme.of(context);
    final showCaption =
        widget.caption != null && widget.size == CountdownRingSize.large;

    return SizedBox.square(
      dimension: diameter,
      child: CustomPaint(
        painter: _RingPainter(
          secondsLeft: _secondsLeft,
          totalSeconds: _totalSeconds,
          palette: palette,
          strokeWidth: stroke,
        ),
        child: Padding(
          padding: EdgeInsets.all(stroke + 10),
          child: Center(
            // FittedBox keeps the digits inside the ring with large fonts.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValueListenableBuilder<int>(
                    valueListenable: _wholeSeconds,
                    builder: (context, seconds, _) => Text(
                      formatCountdown(seconds),
                      maxLines: 1,
                      style: digits.copyWith(
                        color: _digitColor(context, seconds),
                      ),
                    ),
                  ),
                  if (showCaption)
                    Text(
                      widget.caption!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPill(BuildContext context, _RingPalette palette) {
    final scheme = Theme.of(context).colorScheme;
    final status = context.statusColors;
    return ValueListenableBuilder<int>(
      valueListenable: _wholeSeconds,
      builder: (context, seconds, ring) {
        final Color background = seconds <= CountdownThresholds.dangerSeconds
            ? status.dangerContainer
            : seconds <= CountdownThresholds.warningSeconds
            ? status.warningContainer
            : scheme.primaryContainer;
        return AnimatedContainer(
          duration: AppDurations.fast,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ring!,
              const SizedBox(width: 6),
              Text(
                formatCountdown(seconds),
                maxLines: 1,
                style: AppTextStyles.countdownPill.copyWith(
                  color: _digitColor(context, seconds, onContainer: true),
                ),
              ),
            ],
          ),
        );
      },
      child: SizedBox.square(
        dimension: 16,
        child: CustomPaint(
          painter: _RingPainter(
            secondsLeft: _secondsLeft,
            totalSeconds: _totalSeconds,
            palette: palette.copyWith(
              track: scheme.onSurface.withValues(alpha: 0.12),
            ),
            strokeWidth: 3,
          ),
        ),
      ),
    );
  }

  Color _digitColor(
    BuildContext context,
    int seconds, {
    bool onContainer = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final status = context.statusColors;
    if (seconds <= CountdownThresholds.dangerSeconds) return status.danger;
    if (seconds <= CountdownThresholds.warningSeconds) return status.warning;
    return onContainer ? scheme.onPrimaryContainer : scheme.onSurface;
  }
}

/// The colours the ring moves through as time runs out.
@immutable
class _RingPalette {
  const _RingPalette({
    required this.normal,
    required this.warning,
    required this.danger,
    required this.track,
  });

  final Color normal;
  final Color warning;
  final Color danger;
  final Color track;

  _RingPalette copyWith({Color? track}) => _RingPalette(
    normal: normal,
    warning: warning,
    danger: danger,
    track: track ?? this.track,
  );

  /// Blue above 30 s, amber from 30 s, red from 10 s. Each change is a short
  /// two-second blend made with a [ColorTween] instead of a hard jump.
  Color colorFor(double secondsLeft) {
    if (secondsLeft > CountdownThresholds.warningSeconds) return normal;
    if (secondsLeft > 28) {
      final t = (CountdownThresholds.warningSeconds - secondsLeft) / 2;
      return ColorTween(begin: normal, end: warning).transform(t)!;
    }
    if (secondsLeft > CountdownThresholds.dangerSeconds) return warning;
    if (secondsLeft > 8) {
      final t = (CountdownThresholds.dangerSeconds - secondsLeft) / 2;
      return ColorTween(begin: warning, end: danger).transform(t)!;
    }
    return danger;
  }

  @override
  bool operator ==(Object other) =>
      other is _RingPalette &&
      other.normal == normal &&
      other.warning == warning &&
      other.danger == danger &&
      other.track == track;

  @override
  int get hashCode => Object.hash(normal, warning, danger, track);
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.secondsLeft,
    required this.totalSeconds,
    required this.palette,
    required this.strokeWidth,
  }) : super(repaint: secondsLeft); // repaint on every animation tick

  final Animation<double> secondsLeft;
  final double totalSeconds;
  final _RingPalette palette;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // 1. The pale full circle behind the arc.
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = palette.track;
    canvas.drawCircle(center, radius, track);

    // 2. The arc for the time that is left.
    final seconds = secondsLeft.value;
    final fraction = totalSeconds <= 0
        ? 0.0
        : (seconds / totalSeconds).clamp(0.0, 1.0);
    if (fraction <= 0) return;

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = palette.colorFor(seconds);

    // Angles are in radians and 0 points to the right, so -pi/2 is the top.
    // The arc always ends at the top and its start moves clockwise, which
    // makes the ring empty clockwise like a clock hand.
    const top = -math.pi / 2;
    final sweep = 2 * math.pi * fraction;
    canvas.drawArc(rect, top + (2 * math.pi - sweep), sweep, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.secondsLeft != secondsLeft ||
      oldDelegate.totalSeconds != totalSeconds ||
      oldDelegate.palette != palette ||
      oldDelegate.strokeWidth != strokeWidth;
}
