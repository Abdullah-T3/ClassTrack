import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/attendance_logic.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../viewmodels/dashboard_view_model.dart';
import '../ui_text.dart';
import '../widgets/attendance_widgets.dart';
import '../widgets/common.dart';
import '../widgets/formatters.dart';
import '../widgets/message_card.dart';
import 'override_status_sheet.dart';

/// C7. Results of one session: the summary, quiz results (Mode 2) and every
/// enrolled student with their status.
class SessionResultsScreen extends StatelessWidget {
  const SessionResultsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DashboardViewModel>();
    final session = vm.session;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final rows = vm.rows;
    final error = vm.errorMessage;

    return Scaffold(
      appBar: AppBar(
        title: const Text(UiText.sessionResults),
        actions: [
          if (vm.canExport)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: vm.isExporting
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : IconButton(
                      key: const Key('exportCsvButton'),
                      tooltip: UiText.exportCsv,
                      icon: const Icon(Icons.ios_share_rounded),
                      onPressed: vm.exportCsv,
                    ),
            ),
        ],
      ),
      body: SafeArea(
        child: !vm.hasLoaded
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.sm,
                  AppSpacing.screen,
                  AppSpacing.xxl,
                ),
                children: [
                  if (vm.isFinalizing) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      UiText.savingResults,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (error != null) ...[
                    MessageCard(kind: MessageKind.error, title: error),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  _SummaryCard(vm: vm),
                  if (session.isQuiz) ...[
                    const SizedBox(height: AppSpacing.lg),
                    _QuizResultsCard(vm: vm),
                  ],
                  const SizedBox(height: AppSpacing.lg),

                  // ---- Filter chips ----
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _filterChip(vm, null, UiText.all),
                        _filterChip(
                          vm,
                          AttendanceStatus.present,
                          UiText.present,
                        ),
                        _filterChip(
                          vm,
                          AttendanceStatus.rejected,
                          UiText.rejected,
                        ),
                        _filterChip(vm, AttendanceStatus.absent, UiText.absent),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (vm.canChangeStatuses) ...[
                    Text(
                      UiText.changeStatusHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],

                  // ---- Every enrolled student ----
                  Card(
                    child: rows.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(AppSpacing.xxl),
                            child: Text(
                              UiText.noStudentsInFilter,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        : Column(
                            children: [
                              for (var i = 0; i < rows.length; i++) ...[
                                if (i > 0)
                                  const Divider(indent: 16, endIndent: 16),
                                _ResultRow(
                                  key: ValueKey('row-${rows[i].studentId}'),
                                  row: rows[i],
                                  score: vm.scoreForRow(rows[i]),
                                  running: vm.isRunning,
                                  onTap: vm.canOverride(rows[i])
                                      ? () => _openOverride(
                                          context,
                                          vm,
                                          rows[i].record!,
                                        )
                                      : null,
                                ),
                              ],
                            ],
                          ),
                  ),
                ],
              ),
      ),
    );
  }

  Future<void> _openOverride(
    BuildContext context,
    DashboardViewModel vm,
    AttendanceRecord record,
  ) async {
    vm.clearError();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ChangeNotifierProvider<DashboardViewModel>.value(
        value: vm,
        child: OverrideStatusSheet(record: record),
      ),
    );
    if (saved == true && context.mounted) {
      showAppSnackBar(context, UiText.statusChanged);
    }
  }

  Widget _filterChip(
    DashboardViewModel vm,
    AttendanceStatus? status,
    String label,
  ) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: ChoiceChip(
        key: Key('filter-${status?.name ?? 'all'}'),
        label: Text(label),
        selected: vm.filter == status,
        onSelected: (_) => vm.setFilter(status),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.vm});

  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final session = vm.session;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;

    Widget legend(Color color, String label, int count) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text('$label $count', style: theme.textTheme.bodyMedium),
      ],
    );

    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(session.className, style: theme.textTheme.titleMedium),
            const SizedBox(height: 2),
            Text(
              formatDateTime(session.startTime),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  modeIcon(session.mode),
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    UiText.radiusAndMode(
                      UiText.meters(session.radius),
                      UiText.modeLabel(session.mode),
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              UiText.presentOf(vm.presentCount, vm.totalCount),
              key: const Key('resultsSummary'),
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.md),
            ProportionBar(
              present: vm.presentCount,
              rejected: vm.rejectedCount,
              absent: vm.absentCount,
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: 6,
              children: [
                legend(status.success, UiText.present, vm.presentCount),
                legend(status.danger, UiText.rejected, vm.rejectedCount),
                legend(
                  status.neutral.withValues(alpha: 0.5),
                  UiText.absent,
                  vm.absentCount,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Mode 2 only: the average score and how many students got 0 to 5.
class _QuizResultsCard extends StatelessWidget {
  const _QuizResultsCard({required this.vm});

  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final average = vm.averageScore;
    return SectionCard(
      title: UiText.quizResults,
      child: !vm.hasQuizResults || average == null
          ? Text(
              UiText.noSubmissions,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (vm.quiz != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(
                      vm.quiz!.title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      average.toStringAsFixed(1),
                      key: const Key('averageScore'),
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: scheme.primary,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 6),
                      child: Text(
                        '/ $quizQuestionCount · ${UiText.averageScore}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                ScoreBars(counts: vm.scoreDistribution),
              ],
            ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    super.key,
    required this.row,
    required this.score,
    required this.running,
    this.onTap,
  });

  final AttendanceRow row;

  /// Quiz score out of 5, or null.
  final int? score;
  final bool running;

  /// Opens the "Change status" sheet; null when the row cannot be changed.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final record = row.record;
    // After the session, a student without a record counts as absent.
    final AttendanceStatus? status =
        row.status ?? (running ? null : AttendanceStatus.absent);

    // Absent students have no time or distance, so no detail line. A
    // status the teacher changed shows the reason instead.
    final String? detail = record == null
        ? null
        : overrideNote(record) ??
              (record.isAbsent
                  ? null
                  : '${formatTimeWithSeconds(record.time)} · '
                        '${formatDistance(record.distance)}'
                        '${record.isMocked ? ' · ${UiText.mockFlag}' : ''}');
    return RecordTile(
      title: row.studentName,
      subtitle: row.studentNumber,
      detail: detail,
      onTap: onTap,
      trailingText: score == null ? null : UiText.scoreOf(score!),
      trailing: status == null
          ? Text(
              UiText.notYet,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: context.statusColors.neutral,
              ),
            )
          : AttendanceChip(status: status),
    );
  }
}
