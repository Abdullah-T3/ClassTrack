import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../viewmodels/student_class_view_model.dart';
import '../routes.dart';
import '../ui_text.dart';
import '../widgets/attendance_widgets.dart';
import '../widgets/common.dart';
import '../widgets/countdown_ring.dart';
import '../widgets/formatters.dart';
import '../widgets/message_card.dart';

/// D4. A student's view of one class: the running session (if any) and
/// their own attendance in this class.
class StudentClassDetailScreen extends StatelessWidget {
  const StudentClassDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<StudentClassViewModel>();
    final theme = Theme.of(context);
    final active = vm.activeSession;
    final error = vm.errorMessage;
    final history = vm.history;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          vm.classRoom.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: !vm.hasLoaded
            ? ListView(
                padding: const EdgeInsets.all(AppSpacing.screen),
                children: const [SkeletonList(count: 2)],
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.sm,
                  AppSpacing.screen,
                  AppSpacing.xxl,
                ),
                children: [
                  if (error != null) ...[
                    MessageCard(kind: MessageKind.error, title: error),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  // The session card appears and disappears smoothly.
                  AnimatedSwitcher(
                    duration: AppDurations.banner,
                    child: active == null
                        ? _NoSessionCard(key: const ValueKey('none'))
                        : _ActiveSessionCard(
                            key: ValueKey('active-${active.id}'),
                            session: active,
                            record: vm.activeRecord,
                            onOpen: () => AppRoutes.openSession(
                              context,
                              active,
                              vm.student,
                            ),
                          ),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // ---- My attendance ----
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          UiText.myAttendance,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      TextButton(
                        onPressed: () => AppRoutes.openHistory(
                          context,
                          vm.student,
                          classId: vm.classRoom.id,
                        ),
                        child: const Text(UiText.seeAll),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  // No summary before the first session: "0 of 0" says
                  // nothing the empty list below does not.
                  if (vm.finishedSessionCount > 0) ...[
                    _AttendanceSummaryCard(
                      present: vm.presentCount,
                      total: vm.finishedSessionCount,
                      rate: vm.attendanceRate,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  _HistoryCard(history: history),
                ],
              ),
      ),
    );
  }
}

class _NoSessionCard extends StatelessWidget {
  const _NoSessionCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Row(
          children: [
            Icon(Icons.event_busy_outlined, color: scheme.onSurfaceVariant),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                UiText.noActiveSession,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The running session: a medium countdown ring, the mode, and either the
/// button to take part or the result the student already has.
class _ActiveSessionCard extends StatelessWidget {
  const _ActiveSessionCard({
    super.key,
    required this.session,
    required this.record,
    required this.onOpen,
  });

  final AttendanceSession session;
  final AttendanceRecord? record;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final record = this.record;

    return Container(
      padding: AppSpacing.cardPadding,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: AppRadius.cardBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CountdownRing(
                expiryTime: session.expiryTime,
                total: session.duration,
                size: CountdownRingSize.medium,
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      UiText.sessionActive,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(
                          modeIcon(session.mode),
                          size: 18,
                          color: scheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            UiText.radiusAndMode(
                              UiText.meters(session.radius),
                              UiText.modeLabel(session.mode),
                            ),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (record == null)
            PrimaryButton(
              key: const Key('openSessionButton'),
              label: session.isQuiz ? UiText.startQuiz : UiText.punchInNow,
              icon: session.isQuiz ? Icons.quiz_outlined : Icons.fingerprint,
              onPressed: onOpen,
            )
          else ...[
            // The student already has a record for this session.
            MessageCard(
              kind: record.isPresent ? MessageKind.success : MessageKind.error,
              title: record.isPresent
                  ? AppStrings.attendanceRecorded
                  : AppStrings.outsideAllowedArea,
              message: UiText.earlierResult(
                UiText.statusLabel(record.status),
                formatTime(record.time),
              ),
            ),
            if (session.isQuiz) ...[
              const SizedBox(height: AppSpacing.sm),
              SecondaryButton(label: UiText.viewResult, onPressed: onOpen),
            ],
          ],
        ],
      ),
    );
  }
}

/// "Present 7 of 9 sessions" with a bar that grows to the attendance rate.
/// The three numbers come from the ViewModel.
class _AttendanceSummaryCard extends StatelessWidget {
  const _AttendanceSummaryCard({
    required this.present,
    required this.total,
    required this.rate,
  });

  final int present;
  final int total;
  final double rate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              UiText.presentOfSessions(present, total),
              key: const Key('attendanceSummary'),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              // The bar grows to the attendance rate.
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: rate),
                duration: AppDurations.button,
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  color: context.statusColors.success,
                  backgroundColor: context.statusColors.neutralContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The student's past sessions in this class, newest first.
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.history});

  final List<AttendanceRecord> history;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (history.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(
            UiText.noSessionsYet,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return Card(
      child: Column(
        children: [
          for (var i = 0; i < history.length; i++) ...[
            if (i > 0) const Divider(indent: 16, endIndent: 16),
            HistoryRecordTile(record: history[i]),
          ],
        ],
      ),
    );
  }
}
