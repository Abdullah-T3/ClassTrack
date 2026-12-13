import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// One class in the teacher's or the student's list.
class ClassCard extends StatelessWidget {
  const ClassCard({
    super.key,
    required this.name,
    required this.subtitle,
    this.joinCode,
    this.trailing,
    this.footer,
    this.onTap,
  });

  final String name;

  /// Teacher name (student list) or student count (teacher list).
  final String subtitle;

  /// Shown as a small monospace chip (teacher list only).
  final String? joinCode;

  /// Usually a status chip, placed at the top right.
  final Widget? trailing;

  /// Extra line at the bottom, for example the last attendance result.
  final Widget? footer;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;

    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: AppSpacing.cardPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onTap != null && trailing == null)
                    Icon(Icons.chevron_right, color: status.neutral),
                ],
              ),
              if (joinCode != null || trailing != null || footer != null) ...[
                const SizedBox(height: AppSpacing.md),
                // Wrap moves the chips to a second line with large fonts
                // instead of overflowing.
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (joinCode != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: status.neutralContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          joinCode!,
                          style: AppTextStyles.code.copyWith(
                            fontSize: 13,
                            letterSpacing: 2,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                    ?trailing,
                    ?footer,
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
