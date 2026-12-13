import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'pulsing_dot.dart';

/// The statuses a chip can show. Every status has a colour, an icon and a
/// text label, so it never depends on colour alone (accessibility).
enum StatusKind { present, rejected, absent, active, closed, submitted }

class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.kind,
    required this.label,
    this.dense = false,
  });

  final StatusKind kind;
  final String label;

  /// Smaller padding for use inside list rows.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = context.statusColors;

    final (Color fg, Color bg, IconData? icon) = switch (kind) {
      StatusKind.present => (
        status.success,
        status.successContainer,
        Icons.check_circle,
      ),
      StatusKind.rejected => (
        status.danger,
        status.dangerContainer,
        Icons.cancel,
      ),
      StatusKind.absent => (
        status.neutral,
        status.neutralContainer,
        Icons.remove_circle_outline,
      ),
      StatusKind.active => (scheme.primary, scheme.primaryContainer, null),
      StatusKind.closed => (
        status.neutral,
        status.neutralContainer,
        Icons.lock_clock_outlined,
      ),
      StatusKind.submitted => (
        scheme.primary,
        scheme.primaryContainer,
        Icons.task_alt,
      ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 10,
        vertical: dense ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: 16, color: fg)
          else
            // "Active" uses a pulsing dot instead of an icon.
            SizedBox.square(
              dimension: 16,
              child: Center(child: PulsingDot(color: fg, size: 8)),
            ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
