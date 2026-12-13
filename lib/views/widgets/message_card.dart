import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

enum MessageKind { success, error, warning, info }

/// A result or problem message: icon, one bold line, one line of
/// explanation and an optional action button.
class MessageCard extends StatelessWidget {
  const MessageCard({
    super.key,
    required this.kind,
    required this.title,
    this.message,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.busy = false,
  });

  final MessageKind kind;

  /// The bold line, for example "Outside allowed area".
  final String title;

  /// The explanation, for example "You are 64 m away. The limit is 25 m."
  final String? message;

  /// Overrides the default icon of the [kind].
  final IconData? icon;

  final String? actionLabel;
  final VoidCallback? onAction;

  /// Shows a spinner in the action button.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;

    final (Color fg, Color bg, IconData defaultIcon) = switch (kind) {
      MessageKind.success => (
        status.success,
        status.successContainer,
        Icons.check_circle,
      ),
      MessageKind.error => (status.danger, status.dangerContainer, Icons.error),
      MessageKind.warning => (
        status.warning,
        status.warningContainer,
        Icons.warning_amber_rounded,
      ),
      MessageKind.info => (scheme.primary, scheme.primaryContainer, Icons.info),
    };

    return Semantics(
      // Screen readers announce the result as soon as it appears.
      liveRegion: true,
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: AppRadius.cardBorder,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon ?? defaultIcon, color: fg, size: 26),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.onSurface,
                        ),
                      ),
                      if (message != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          message!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurface.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton(
                  onPressed: busy ? null : onAction,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(96, AppSizes.touchTarget),
                    backgroundColor: fg,
                    foregroundColor: bg,
                  ),
                  child: busy
                      ? SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: bg,
                          ),
                        )
                      : Text(actionLabel!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Cross-fades between result messages (250 ms). Give each message a
/// different [messageKey] so the switcher knows it changed.
class MessageSwitcher extends StatelessWidget {
  const MessageSwitcher({super.key, required this.child, this.messageKey});

  /// The current message, or null for no message.
  final Widget? child;
  final Object? messageKey;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppDurations.fast,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.topCenter,
        children: [...previousChildren, ?currentChild],
      ),
      child: child == null
          ? const SizedBox(key: ValueKey('no-message'), width: double.infinity)
          : KeyedSubtree(key: ValueKey(messageKey), child: child!),
    );
  }
}

/// The place above a form's submit button where an error card fades in.
/// Shows nothing while [message] is null.
class FormErrorSlot extends StatelessWidget {
  const FormErrorSlot({super.key, required this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    return MessageSwitcher(
      messageKey: message,
      child: message == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: MessageCard(kind: MessageKind.error, title: message),
            ),
    );
  }
}
