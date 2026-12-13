import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';

/// What the PUNCH IN button is showing.
enum PunchButtonState {
  /// Blue, waiting for a tap.
  idle,

  /// The attempt was sent and the app is waiting for the answer.
  submitting,

  /// Green with a check mark.
  accepted,

  /// Red, and the button shakes once.
  rejected,

  /// Grey: the session expired, a record already exists, or the location is
  /// not ready yet.
  disabled,
}

/// The large PUNCH IN button.
///
/// IMPLICIT ANIMATION 1: an [AnimatedContainer] animates colour, height,
/// margin and corner radius by itself whenever [state] changes. No controller
/// is needed: Flutter compares the old and the new values and animates
/// between them for [AppDurations.button] (400 ms).
///
/// EXPLICIT ANIMATION 2: a short shake when the attempt is rejected. This one
/// needs an [AnimationController] because it must be started by code at a
/// precise moment, and it follows a path (left, right, left ...) that a
/// simple "animate to the new value" cannot describe.
class PunchButton extends StatefulWidget {
  const PunchButton({
    super.key,
    required this.state,
    required this.onPressed,
    required this.label,
    required this.submittingLabel,
    this.acceptedLabel,
    this.rejectedLabel,
    this.icon,
  });

  final PunchButtonState state;

  /// Only called while [state] is [PunchButtonState.idle].
  final VoidCallback? onPressed;

  /// "PUNCH IN".
  final String label;

  /// "Checking…".
  final String submittingLabel;

  /// Optional short text under the check mark / cross.
  final String? acceptedLabel;
  final String? rejectedLabel;

  final IconData? icon;

  @override
  State<PunchButton> createState() => _PunchButtonState();
}

class _PunchButtonState extends State<PunchButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shakeController;

  /// Horizontal offset in dp during the shake: three swings of +-10 dp that
  /// end back at 0. Each TweenSequenceItem is one leg of the movement and
  /// `weight` is its share of the 400 ms.
  late final Animation<double> _shakeOffset;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this, // ticks in step with the screen refresh
      duration: AppDurations.button,
    );
    _shakeOffset =
        TweenSequence<double>([
          TweenSequenceItem(tween: Tween(begin: 0, end: -10), weight: 1),
          TweenSequenceItem(tween: Tween(begin: -10, end: 10), weight: 2),
          TweenSequenceItem(tween: Tween(begin: 10, end: -10), weight: 2),
          TweenSequenceItem(tween: Tween(begin: -10, end: 10), weight: 2),
          TweenSequenceItem(tween: Tween(begin: 10, end: 0), weight: 1),
        ]).animate(
          CurvedAnimation(parent: _shakeController, curve: Curves.easeInOut),
        );
  }

  @override
  void didUpdateWidget(PunchButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final becameRejected =
        widget.state == PunchButtonState.rejected &&
        oldWidget.state != PunchButtonState.rejected;
    if (becameRejected) _playRejected();

    final becameAccepted =
        widget.state == PunchButtonState.accepted &&
        oldWidget.state != PunchButtonState.accepted;
    if (becameAccepted) HapticFeedback.lightImpact();
  }

  void _playRejected() {
    HapticFeedback.mediumImpact(); // short vibration with the shake
    // Respect the system "remove animations" accessibility setting.
    if (MediaQuery.of(context).disableAnimations) return;
    _shakeController.forward(from: 0); // restart from the beginning
  }

  @override
  void dispose() {
    _shakeController.dispose(); // stop the ticker when the button is removed
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = context.statusColors;
    final state = widget.state;

    final Color color = switch (state) {
      PunchButtonState.idle ||
      PunchButtonState.submitting => status.fillPrimary,
      PunchButtonState.accepted => status.fillSuccess,
      PunchButtonState.rejected => status.fillDanger,
      PunchButtonState.disabled => status.fillDisabled,
    };
    final accepted = state == PunchButtonState.accepted;
    final enabled = state == PunchButtonState.idle && widget.onPressed != null;

    // AnimatedBuilder rebuilds only the Transform while the shake plays. The
    // button itself is passed as `child`, so it is built once and reused.
    return AnimatedBuilder(
      animation: _shakeOffset,
      builder: (context, child) => Transform.translate(
        offset: Offset(_shakeOffset.value, 0),
        child: child,
      ),
      child: Semantics(
        button: true,
        enabled: enabled,
        label: _semanticLabel(state),
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: AppDurations.button,
          curve: Curves.easeOut,
          // Accepted: slightly smaller and rounder.
          height: accepted ? 156 : 180,
          margin: EdgeInsets.symmetric(horizontal: accepted ? 28 : 0),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(accepted ? 78 : 28),
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: const Key('punchButton'),
              onTap: enabled ? widget.onPressed : null,
              child: Center(
                // Cross-fades the content (label, spinner, check, cross).
                child: AnimatedSwitcher(
                  duration: AppDurations.fast,
                  child: _content(state, status.onFill),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _semanticLabel(PunchButtonState state) => switch (state) {
    PunchButtonState.submitting => widget.submittingLabel,
    PunchButtonState.accepted => widget.acceptedLabel ?? widget.label,
    PunchButtonState.rejected => widget.rejectedLabel ?? widget.label,
    _ => widget.label,
  };

  Widget _content(PunchButtonState state, Color onFill) {
    final labelStyle = TextStyle(
      color: onFill,
      fontSize: 24,
      fontWeight: FontWeight.w700,
    );
    final smallStyle = TextStyle(
      color: onFill,
      fontSize: 16,
      fontWeight: FontWeight.w600,
    );

    Widget column(List<Widget> children) => FittedBox(
      // The key tells AnimatedSwitcher that the content changed.
      key: ValueKey(state),
      fit: BoxFit.scaleDown,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );

    switch (state) {
      case PunchButtonState.submitting:
        return column([
          SizedBox.square(
            dimension: 36,
            child: CircularProgressIndicator(strokeWidth: 3.5, color: onFill),
          ),
          const SizedBox(height: 14),
          Text(widget.submittingLabel, style: smallStyle),
        ]);
      case PunchButtonState.accepted:
        return column([
          Icon(Icons.check_rounded, size: 72, color: onFill),
          if (widget.acceptedLabel != null)
            Text(widget.acceptedLabel!, style: smallStyle),
        ]);
      case PunchButtonState.rejected:
        return column([
          Icon(Icons.close_rounded, size: 64, color: onFill),
          if (widget.rejectedLabel != null)
            Text(widget.rejectedLabel!, style: smallStyle),
        ]);
      case PunchButtonState.idle:
      case PunchButtonState.disabled:
        return column([
          if (widget.icon != null) ...[
            Icon(widget.icon, size: 52, color: onFill),
            const SizedBox(height: 10),
          ],
          Text(widget.label, style: labelStyle),
        ]);
    }
  }
}
