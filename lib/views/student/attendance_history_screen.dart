import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../viewmodels/history_view_model.dart';
import '../shared/system_screens.dart';
import '../ui_text.dart';
import '../widgets/attendance_widgets.dart';
import '../widgets/common.dart';
import '../widgets/formatters.dart';
import '../widgets/score_ring.dart';

/// D8. The student's attendance history across all classes, with status and
/// class filters, a summary ring and a list grouped by month.
class AttendanceHistoryScreen extends StatelessWidget {
  const AttendanceHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HistoryViewModel>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final error = vm.errorMessage;
    final groups = vm.groupedByMonth;

    final Widget body;
    if (!vm.hasLoaded) {
      body = ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: const [SkeletonList(height: 72)],
      );
    } else if (error != null && vm.totalCount == 0) {
      body = ErrorView(detail: error);
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.sm,
          AppSpacing.screen,
          AppSpacing.xxl,
        ),
        children: [
          // ---- Status filter ----
          _StatusFilterBar(vm: vm),
          // ---- Class filter, only with more than one class ----
          if (vm.classes.length > 1) ...[
            const SizedBox(height: AppSpacing.sm),
            _ClassFilterBar(vm: vm),
          ],
          const SizedBox(height: AppSpacing.lg),
          // No 0% ring before there is anything to count.
          if (vm.totalCount > 0) ...[
            _SummaryCard(vm: vm),
            const SizedBox(height: AppSpacing.lg),
          ],

          if (groups.isEmpty)
            const _EmptyHistory()
          else
            // ---- Records grouped by month ----
            for (final entry in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.sm,
                  bottom: AppSpacing.sm,
                ),
                child: Text(
                  formatMonthYear(entry.key),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < entry.value.length; i++) ...[
                      if (i > 0) const Divider(indent: 16, endIndent: 16),
                      HistoryRecordTile(
                        record: entry.value[i],
                        className: vm.classNameFor(entry.value[i].classId),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text(UiText.attendanceHistory)),
      body: SafeArea(child: body),
    );
  }
}

/// Attendance percentage as a ring, with the three counts beside it.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.vm});

  final HistoryViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = context.statusColors;

    Widget count(Color color, IconData icon, String label, int value) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
              Text(
                '$value',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontFeatures: AppTextStyles.tabular,
                ),
              ),
            ],
          ),
        );

    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Row(
          children: [
            ScoreRing(
              size: 104,
              strokeWidth: 10,
              fraction: vm.attendanceRate,
              color: status.success,
              caption: UiText.attendanceRate,
              labelBuilder: (t) => '${(t * 100).round()}%',
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  count(
                    status.success,
                    Icons.check_circle,
                    UiText.present,
                    vm.presentCount,
                  ),
                  count(
                    status.danger,
                    Icons.cancel,
                    UiText.rejected,
                    vm.rejectedCount,
                  ),
                  count(
                    status.neutral,
                    Icons.remove_circle_outline,
                    UiText.absent,
                    vm.absentCount,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// All / Present / Rejected / Absent.
class _StatusFilterBar extends StatelessWidget {
  const _StatusFilterBar({required this.vm});

  final HistoryViewModel vm;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _statusChip(null, UiText.all),
          _statusChip(AttendanceStatus.present, UiText.present),
          _statusChip(AttendanceStatus.rejected, UiText.rejected),
          _statusChip(AttendanceStatus.absent, UiText.absent),
        ],
      ),
    );
  }

  Widget _statusChip(AttendanceStatus? status, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: ChoiceChip(
        key: Key('historyFilter-${status?.name ?? 'all'}'),
        label: Text(label),
        selected: vm.statusFilter == status,
        onSelected: (_) => vm.setStatusFilter(status),
      ),
    );
  }
}

/// "All classes" and one chip per class.
class _ClassFilterBar extends StatelessWidget {
  const _ClassFilterBar({required this.vm});

  final HistoryViewModel vm;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _classChip(null, UiText.allClasses),
          for (final classRoom in vm.classes)
            _classChip(classRoom.id, classRoom.name),
        ],
      ),
    );
  }

  Widget _classChip(String? classId, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: ChoiceChip(
        label: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 200),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        selected: vm.classFilter == classId,
        onSelected: (_) => vm.setClassFilter(classId),
      ),
    );
  }
}

/// Shown when no record matches the filters.
class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxxl),
      child: Column(
        children: [
          Icon(
            Icons.event_note_outlined,
            size: 48,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            UiText.noSessionsYet,
            key: const Key('historyEmpty'),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
