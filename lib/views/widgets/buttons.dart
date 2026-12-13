import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Full-width 56 dp primary button with a built-in loading state.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
    this.danger = false,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;

  /// Shows a spinner instead of the label and ignores taps.
  final bool loading;
  final IconData? icon;

  /// Red version, used for destructive confirmations.
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final status = context.statusColors;
    final style = danger
        ? FilledButton.styleFrom(
            backgroundColor: status.fillDanger,
            foregroundColor: status.onFill,
          )
        : FilledButton.styleFrom(
            backgroundColor: status.fillPrimary,
            foregroundColor: status.onFill,
          );
    final Widget child = loading
        ? SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: status.onFill,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        // While loading, keep the button coloured but ignore taps.
        onPressed: loading ? () {} : onPressed,
        style: style,
        child: child,
      ),
    );
  }
}

/// Full-width outlined button.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final status = context.statusColors;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: danger
            ? OutlinedButton.styleFrom(
                foregroundColor: status.danger,
                side: BorderSide(color: status.danger),
              )
            : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}
