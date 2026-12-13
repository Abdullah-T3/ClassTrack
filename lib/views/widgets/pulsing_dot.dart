import 'package:flutter/material.dart';

/// A small dot with a soft halo that grows and fades, used for "Live" and
/// "Session active".
///
/// It repeats for as long as it is on screen. In widget tests use
/// `tester.pump(duration)` instead of `pumpAndSettle()` on screens that show
/// it, because a repeating animation never settles.
class PulsingDot extends StatefulWidget {
  const PulsingDot({super.key, required this.color, this.size = 10});

  final Color color;
  final double size;

  @override
  State<PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // No movement when the user turned animations off in system settings.
    if (MediaQuery.of(context).disableAnimations) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final halo = widget.size * 2;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: halo,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Halo: scales from the dot size to twice the size while fading.
              AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  final t = Curves.easeOut.transform(_controller.value);
                  return Opacity(
                    opacity: (1 - t) * 0.45,
                    child: Transform.scale(scale: 0.5 + 0.5 * t, child: child),
                  );
                },
                child: Container(
                  width: halo,
                  height: halo,
                  decoration: BoxDecoration(
                    color: widget.color,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  color: widget.color,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
