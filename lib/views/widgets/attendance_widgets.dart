import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../ui_text.dart';
import 'common.dart';
import 'formatters.dart';
import 'status_chip.dart';

/// Maps a record status from the model to the chip that shows it.
StatusKind statusKindFor(AttendanceStatus status) => switch (status) {
  AttendanceStatus.present => StatusKind.present,
  AttendanceStatus.rejected => StatusKind.rejected,
  AttendanceStatus.absent => StatusKind.absent,
};

/// Chip for an attendance status, with its standard label.
class AttendanceChip extends StatelessWidget {
  const AttendanceChip({super.key, required this.status, this.dense = true});

  final AttendanceStatus status;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return StatusChip(
      kind: statusKindFor(status),
      label: UiText.statusLabel(status),
      dense: dense,
    );
  }
}

/// Icon for a session mode: a pin for Punch-In, a quiz sheet for Quiz.
IconData modeIcon(SessionMode mode) =>
    mode == SessionMode.quiz ? Icons.quiz_outlined : Icons.location_on_outlined;

/// One row of an attendance list: title, up to two detail lines, and a
/// chip (or any widget) on the right.
class RecordTile extends StatelessWidget {
  const RecordTile({
    super.key,
    required this.title,
    this.subtitle,
    this.detail,
    this.detailColor,
    this.leading,
    this.trailing,
    this.trailingText,
    this.onTap,
  });

  final String title;
  final String? subtitle;

  /// Second line, for example "10:02:41 · 12 m".
  final String? detail;
  final Color? detailColor;
  final Widget? leading;
  final Widget? trailing;

  /// Small text above the trailing chip, for example "4/5".
  final String? trailingText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: 10,
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontFeatures: AppTextStyles.tabular,
                        ),
                      ),
                    if (detail != null)
                      Text(
                        detail!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: detailColor ?? scheme.onSurfaceVariant,
                          fontFeatures: AppTextStyles.tabular,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (trailingText != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        trailingText!,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontFeatures: AppTextStyles.tabular,
                        ),
                      ),
                    ),
                  ?trailing,
                ],
              ),
              if (onTap != null)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Icon(
                    Icons.chevron_right,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Plays a short "slide down and fade in" once, when the widget first
/// appears. Wrapping each dashboard row in it makes a new punch-in slide in
/// at the top of the live list (250 ms).
class SlideInOnAppear extends StatelessWidget {
  const SlideInOnAppear({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: AppDurations.fast,
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: t, // the row grows from 0 to its full height
            child: Transform.translate(
              offset: Offset(0, -12 * (1 - t)),
              child: child,
            ),
          ),
        ),
      ),
      child: child,
    );
  }
}

/// One of the three counters on the dashboard: a big number over a label
/// with an icon, in the colour of its status.
class CounterTile extends StatelessWidget {
  const CounterTile({
    super.key,
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
    required this.background,
  });

  final int value;
  final String label;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: '$value $label',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: background,
          borderRadius: AppRadius.cardBorder,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedCount(
              value: value,
              style: theme.textTheme.displaySmall?.copyWith(color: color),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Thin three-colour bar: green present, red rejected, grey absent.
class ProportionBar extends StatelessWidget {
  const ProportionBar({
    super.key,
    required this.present,
    required this.rejected,
    required this.absent,
  });

  final int present;
  final int rejected;
  final int absent;

  @override
  Widget build(BuildContext context) {
    final status = context.statusColors;
    final total = present + rejected + absent;
    if (total == 0) {
      return Container(
        height: 8,
        decoration: BoxDecoration(
          color: status.neutralContainer,
          borderRadius: BorderRadius.circular(4),
        ),
      );
    }
    Widget part(int count, Color color) => count == 0
        ? const SizedBox.shrink()
        : Expanded(
            flex: count,
            child: Container(height: 8, color: color),
          );
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Row(
          children: [
            part(present, status.success),
            part(rejected, status.danger),
            part(absent, status.neutral.withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
  }
}

/// Small bar chart of quiz scores: how many students scored 0 to 5.
class ScoreBars extends StatelessWidget {
  const ScoreBars({super.key, required this.counts});

  /// Six values: students who scored 0, 1, 2, 3, 4 and 5.
  final List<int> counts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final maxCount = counts.fold<int>(0, (a, b) => a > b ? a : b);
    const chartHeight = 72.0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var score = 0; score < counts.length; score++)
          Expanded(
            child: Semantics(
              label: '${counts[score]} students scored $score',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Empty bars get no "0" label: the bar itself says it.
                    Text(
                      counts[score] == 0 ? '' : '${counts[score]}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // The bar grows to its height when the data arrives.
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        end: maxCount == 0 ? 0 : counts[score] / maxCount,
                      ),
                      duration: AppDurations.button,
                      curve: Curves.easeOut,
                      builder: (context, t, _) => Container(
                        height: 4 + (chartHeight - 4) * t,
                        decoration: BoxDecoration(
                          color: counts[score] == 0
                              ? scheme.primaryContainer
                              : scheme.primary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text('$score', style: theme.textTheme.labelMedium),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// "Changed by teacher: [reason]" for a status the teacher changed by hand,
/// or null. Used by every list that shows a student's record.
String? overrideNote(AttendanceRecord record) => record.isOverridden
    ? UiText.changedByTeacher(record.overrideReason!)
    : null;

/// One past session of the student: date, mode icon, status and quiz score.
class HistoryRecordTile extends StatelessWidget {
  const HistoryRecordTile({super.key, required this.record, this.className});

  final AttendanceRecord record;

  /// Shown on the history screen, where records of several classes mix.
  final String? className;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RecordTile(
      leading: Icon(modeIcon(record.mode), color: scheme.primary),
      title: formatDateTime(record.time),
      subtitle: className == null || className!.isEmpty
          ? UiText.modeLabel(record.mode)
          : '$className · ${UiText.modeLabel(record.mode)}',
      detail: overrideNote(record),
      trailingText: record.quizScore == null
          ? null
          : UiText.scoreOf(record.quizScore!),
      trailing: AttendanceChip(status: record.status),
    );
  }
}
