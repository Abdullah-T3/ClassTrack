import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../viewmodels/dashboard_view_model.dart';
import '../routes.dart';
import '../ui_text.dart';
import '../widgets/attendance_widgets.dart';
import '../widgets/common.dart';
import '../widgets/countdown_ring.dart';
import '../widgets/formatters.dart';
import '../widgets/message_card.dart';
import '../widgets/pulsing_dot.dart';
import '../widgets/status_chip.dart';

/// C6. The teacher's screen while a session runs: the countdown, three live
/// counters and the attendance list, which fills in as students check in
/// (the list is a stream in [DashboardViewModel]).
class LiveDashboardScreen extends StatelessWidget {
  const LiveDashboardScreen({super.key});

  Future<void> _endNow(BuildContext context) async {
    final vm = context.read<DashboardViewModel>();
    final confirmed = await showConfirmDialog(
      context,
      title: UiText.endNowTitle,
      message: UiText.endNowMessage,
      confirmLabel: UiText.endNow,
      cancelLabel: UiText.cancel,
      danger: true,
    );
    if (confirmed) await vm.endNow();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DashboardViewModel>();
    final session = vm.session;
    final status = context.statusColors;
    final running = vm.isRunning;
    final error = vm.errorMessage;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          session.className,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (running)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                key: const Key('endNowButton'),
                onPressed: () => _endNow(context),
                style: TextButton.styleFrom(foregroundColor: status.danger),
                child: const Text(UiText.endNow),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.sm,
            AppSpacing.screen,
            AppSpacing.xxl,
          ),
          children: [
            // ---- Hero: the countdown, or "Session closed" ----
            AnimatedSwitcher(
              duration: AppDurations.banner,
              child: running
                  ? Center(
                      key: const ValueKey('ring'),
                      child: CountdownRing(
                        expiryTime: session.expiryTime,
                        total: session.duration,
                        caption: UiText.remaining,
                        onFinished: vm.onTimerFinished,
                      ),
                    )
                  : _ClosedHero(
                      key: const ValueKey('closed'),
                      finalizing: vm.isFinalizing,
                      onViewResults: () => AppRoutes.openResults(
                        context,
                        session,
                        replace: true,
                      ),
                    ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // ---- Context line ----
            _ContextLine(session: session),
            const SizedBox(height: AppSpacing.lg),

            // ---- Counters ----
            _CounterRow(vm: vm),
            if (error != null) ...[
              const SizedBox(height: AppSpacing.lg),
              MessageCard(kind: MessageKind.error, title: error),
            ],
            const SizedBox(height: AppSpacing.lg),

            // ---- Live list ----
            _LiveList(vm: vm),
          ],
        ),
      ),
    );
  }
}

class _LiveRow extends StatelessWidget {
  const _LiveRow({
    required this.record,
    required this.score,
    required this.hideScore,
  });

  final AttendanceRecord record;

  /// Quiz score out of 5, or null (Mode 1, or no answer key loaded).
  final int? score;

  /// Quiz mode while the session runs: show "Submitted" without the score.
  final bool hideScore;

  @override
  Widget build(BuildContext context) {
    final status = context.statusColors;
    final time = formatTimeWithSeconds(record.time);
    final distance = formatDistance(record.distance);

    final String detail;
    if (record.isRejected) {
      // The reason for a rejection is shown in small red text.
      final reason = record.isMocked
          ? AppStrings.mockLocation
          : AppStrings.outsideAllowedArea;
      detail = '$time · $reason · $distance';
    } else {
      detail = '$time · $distance';
    }

    final Widget chip = hideScore && record.isPresent
        ? const StatusChip(
            kind: StatusKind.submitted,
            label: UiText.submitted,
            dense: true,
          )
        : AttendanceChip(status: record.status);

    return RecordTile(
      title: record.studentName,
      subtitle: record.studentNumber,
      detail: detail,
      detailColor: record.isRejected ? status.danger : null,
      trailingText: !hideScore && score != null ? UiText.scoreOf(score!) : null,
      trailing: chip,
    );
  }
}

/// Replaces the ring when the timer reaches zero.
class _ClosedHero extends StatelessWidget {
  const _ClosedHero({
    super.key,
    required this.finalizing,
    required this.onViewResults,
  });

  final bool finalizing;
  final VoidCallback onViewResults;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;
    return Column(
      children: [
        Container(
          width: 88,
          height: 88,
          decoration: BoxDecoration(
            color: status.neutralContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.timer_off_outlined,
            size: 44,
            color: status.neutral,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(UiText.sessionClosed, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 2),
        Text(
          finalizing ? UiText.savingResults : UiText.sessionClosedHint,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          key: const Key('viewResultsButton'),
          label: UiText.viewResults,
          loading: finalizing,
          onPressed: onViewResults,
        ),
      ],
    );
  }
}

/// One line under the ring, for example "25 m radius · Punch-In".
class _ContextLine extends StatelessWidget {
  const _ContextLine({required this.session});

  final AttendanceSession session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(modeIcon(session.mode), size: 18, color: scheme.onSurfaceVariant),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            UiText.radiusAndMode(
              UiText.meters(session.radius),
              UiText.modeLabel(session.mode),
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// The three live counters: Present, Rejected and Not yet (Absent once the
/// session is over).
class _CounterRow extends StatelessWidget {
  const _CounterRow({required this.vm});

  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final status = context.statusColors;
    final running = vm.isRunning;
    return Row(
      children: [
        Expanded(
          child: CounterTile(
            key: const Key('presentCounter'),
            value: vm.presentCount,
            label: UiText.present,
            icon: Icons.check_circle,
            color: status.success,
            background: status.successContainer,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: CounterTile(
            key: const Key('rejectedCounter'),
            value: vm.rejectedCount,
            label: UiText.rejected,
            icon: Icons.cancel,
            color: status.danger,
            background: status.dangerContainer,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: CounterTile(
            key: const Key('notYetCounter'),
            // While running: students who have not tried yet.
            // Afterwards the same students count as absent.
            value: running ? vm.notYetCount : vm.absentCount,
            label: running ? UiText.notYet : UiText.absent,
            icon: running ? Icons.hourglass_empty : Icons.remove_circle_outline,
            color: status.neutral,
            background: status.neutralContainer,
          ),
        ),
      ],
    );
  }
}

/// The card with the attendance list, which fills in as students check in.
class _LiveList extends StatelessWidget {
  const _LiveList({required this.vm});

  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;
    final running = vm.isRunning;
    final session = vm.session;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    UiText.attendance,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (running) ...[
                  PulsingDot(color: status.success, size: 8),
                  const SizedBox(width: 4),
                  Text(
                    UiText.live,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: status.success,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!vm.hasLoaded)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.xxl),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (vm.liveRecords.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: Text(
                running ? UiText.waitingForStudents : UiText.noStudentsInFilter,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            )
          else
            for (final record in vm.liveRecords)
              // The key keeps each row's state, so only a row that
              // is new plays the slide-in animation.
              SlideInOnAppear(
                key: ValueKey('record-${record.studentId}'),
                child: _LiveRow(
                  record: record,
                  score: vm.scoreFor(record),
                  hideScore: running && session.isQuiz,
                ),
              ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}
