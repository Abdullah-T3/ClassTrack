import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../viewmodels/class_detail_view_model.dart';
import '../routes.dart';
import '../ui_text.dart';
import '../widgets/attendance_widgets.dart';
import '../widgets/common.dart';
import '../widgets/formatters.dart';
import '../widgets/message_card.dart';
import '../widgets/session_banner.dart';
import '../widgets/status_chip.dart';

/// C3. The teacher's view of one class: join code and QR, students, the
/// quiz, past sessions, and the "Start attendance session" button.
class TeacherClassDetailScreen extends StatelessWidget {
  const TeacherClassDetailScreen({super.key});

  Future<void> _copyCode(BuildContext context, String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (context.mounted) showAppSnackBar(context, AppStrings.joinCodeCopied);
  }

  Future<void> _openQuizEditor(BuildContext context) async {
    final vm = context.read<ClassDetailViewModel>();
    await AppRoutes.openQuizEditor(context, vm.classRoom);
    await vm.loadQuiz(); // show the new quiz state when coming back
  }

  Future<void> _startSession(BuildContext context) async {
    final vm = context.read<ClassDetailViewModel>();
    final session = await AppRoutes.showStartSession(context, vm.classRoom);
    if (session != null && context.mounted) {
      await AppRoutes.openDashboard(context, session);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ClassDetailViewModel>();
    final classRoom = vm.classRoom;
    final active = vm.activeSession;
    final error = vm.errorMessage;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          classRoom.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'copy') _copyCode(context, classRoom.joinCode);
              if (value == 'qr') AppRoutes.openQrFullScreen(context, classRoom);
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'copy', child: Text(UiText.copyCode)),
              PopupMenuItem(value: 'qr', child: Text(UiText.showQr)),
            ],
          ),
        ],
      ),
      // One primary action, pinned in the bottom third.
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.sm,
          AppSpacing.screen,
          AppSpacing.lg,
        ),
        child: active == null
            ? PrimaryButton(
                key: const Key('startSessionButton'),
                label: UiText.startAttendanceSession,
                icon: Icons.play_arrow_rounded,
                onPressed: () => _startSession(context),
              )
            : PrimaryButton(
                label: UiText.openLiveSession,
                icon: Icons.sensors,
                onPressed: () => AppRoutes.openDashboard(context, active),
              ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.sm,
          AppSpacing.screen,
          AppSpacing.xxl,
        ),
        children: [
          SessionBannerSwitcher(
            bannerId: active?.id,
            banner: active == null
                ? null
                : SessionBanner(
                    title: UiText.sessionActive,
                    className: active.className,
                    modeLabel: UiText.modeLabel(active.mode),
                    expiryTime: active.expiryTime,
                    total: active.duration,
                    onTap: () => AppRoutes.openDashboard(context, active),
                  ),
          ),
          if (error != null) ...[
            MessageCard(kind: MessageKind.error, title: error),
            const SizedBox(height: AppSpacing.lg),
          ],
          _JoinCard(
            classRoom: classRoom,
            onCopy: () => _copyCode(context, classRoom.joinCode),
            onOpenQr: () => AppRoutes.openQrFullScreen(context, classRoom),
          ),
          const SizedBox(height: AppSpacing.lg),
          Card(
            child: ListTile(
              key: const Key('studentsRow'),
              leading: const Icon(Icons.groups_outlined),
              title: Text(UiText.studentsEnrolled(vm.studentCount)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showStudents(context, vm.students),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _QuizCard(vm: vm, onEdit: () => _openQuizEditor(context)),
          const SizedBox(height: AppSpacing.xl),
          Text(
            UiText.pastSessions,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          _PastSessions(sessions: vm.pastSessions),
        ],
      ),
    );
  }

  void _showStudents(BuildContext context, List<Enrollment> students) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (context, controller) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      UiText.students,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  Text(
                    UiText.studentCount(students.length),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: students.isEmpty
                  ? const EmptyState(message: UiText.noStudentsYet)
                  : ListView.separated(
                      controller: controller,
                      itemCount: students.length,
                      separatorBuilder: (_, _) => const Divider(indent: 72),
                      itemBuilder: (context, index) {
                        final student = students[index];
                        return ListTile(
                          leading: UserAvatar(
                            initials: initialsOf(student.studentName),
                          ),
                          title: Text(student.studentName),
                          subtitle: Text(student.studentNumber),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Join code in large type on the left, the QR code of the same code on the
/// right. Tapping the QR opens it full screen.
class _JoinCard extends StatelessWidget {
  const _JoinCard({
    required this.classRoom,
    required this.onCopy,
    required this.onOpenQr,
  });

  final ClassRoom classRoom;
  final VoidCallback onCopy;
  final VoidCallback onOpenQr;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    UiText.joinCode,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: SelectableText(
                      classRoom.joinCode,
                      key: const Key('joinCodeText'),
                      style: AppTextStyles.code.copyWith(
                        fontSize: 32,
                        letterSpacing: 6,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextButton.icon(
                    onPressed: onCopy,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.only(right: 12),
                    ),
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text(UiText.copy),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            _QrThumbnail(joinCode: classRoom.joinCode, onTap: onOpenQr),
          ],
        ),
      ),
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({required this.vm, required this.onEdit});

  final ClassDetailViewModel vm;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;
    final hasQuiz = vm.hasQuiz;

    final Widget icon = Icon(
      hasQuiz ? Icons.fact_check_outlined : Icons.quiz_outlined,
      color: hasQuiz ? status.success : scheme.onSurfaceVariant,
    );
    final Widget label = !vm.quizLoaded
        ? const Align(
            alignment: Alignment.centerLeft,
            child: SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                hasQuiz ? UiText.quizReady : UiText.noQuizYet,
                style: theme.textTheme.titleSmall,
              ),
              if (hasQuiz)
                Text(
                  vm.quiz!.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          );
    final Widget button = hasQuiz
        ? OutlinedButton(
            key: const Key('editQuizButton'),
            onPressed: onEdit,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(72, AppSizes.touchTarget),
            ),
            child: const Text(UiText.edit),
          )
        : FilledButton.tonal(
            key: const Key('createQuizButton'),
            onPressed: vm.quizLoaded ? onEdit : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size(72, AppSizes.touchTarget),
            ),
            child: const Text(UiText.createQuiz),
          );

    // On a narrow screen or with large text the button would squeeze the
    // label out of the card, so it moves to its own line.
    final stacked =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(1) > 1.3;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      icon,
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: label),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Align(alignment: Alignment.centerRight, child: button),
                ],
              )
            : Row(
                children: [
                  icon,
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: label),
                  const SizedBox(width: AppSpacing.sm),
                  button,
                ],
              ),
      ),
    );
  }
}

class _PastSessions extends StatelessWidget {
  const _PastSessions({required this.sessions});

  final List<AttendanceSession> sessions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (sessions.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text(
            UiText.noPastSessions,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return Card(
      child: Column(
        children: [
          for (var i = 0; i < sessions.length; i++) ...[
            if (i > 0) const Divider(indent: 16, endIndent: 16),
            _row(context, sessions[i]),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, AttendanceSession session) {
    final scheme = Theme.of(context).colorScheme;
    final present = session.presentCount;
    final total = session.totalCount;
    return RecordTile(
      key: ValueKey('session-${session.id}'),
      leading: Icon(modeIcon(session.mode), color: scheme.primary),
      title: formatDateTime(session.startTime),
      subtitle: UiText.modeLabel(session.mode),
      // The counts are written when the session is closed. Until then the
      // row only says "Closed"; opening it finishes the summary.
      detail: present != null && total != null
          ? UiText.presentOf(present, total)
          : null,
      trailing: present == null
          ? const StatusChip(
              kind: StatusKind.closed,
              label: UiText.closed,
              dense: true,
            )
          : null,
      onTap: () => AppRoutes.openResults(context, session),
    );
  }
}

/// The class QR code at full size, so students can scan it from their seats.
class QrFullScreen extends StatelessWidget {
  const QrFullScreen({super.key, required this.classRoom});

  final ClassRoom classRoom;

  @override
  Widget build(BuildContext context) {
    // Always white with dark text, whatever the theme, for the best contrast.
    // TODO(main-session): raising the screen brightness needs a plugin
    // (for example screen_brightness), which is not in pubspec.yaml.
    const ink = AppColors.text;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: ink,
        title: Text(
          classRoom.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: ink),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final side = constraints.maxWidth.clamp(160.0, 380.0);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    QrImageView(
                      key: const Key('fullScreenQr'),
                      data: classRoom.joinCode,
                      version: QrVersions.auto,
                      size: side,
                      backgroundColor: Colors.white,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const Text(
                      UiText.joinCode,
                      style: TextStyle(color: AppColors.neutral, fontSize: 16),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        classRoom.joinCode,
                        style: AppTextStyles.code.copyWith(
                          fontSize: 56,
                          letterSpacing: 10,
                          color: ink,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The small QR code of the join code. Tapping it opens it full screen.
class _QrThumbnail extends StatelessWidget {
  const _QrThumbnail({required this.joinCode, required this.onTap});

  final String joinCode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      label: UiText.showQr,
      child: InkWell(
        key: const Key('joinQrCode'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        // Fixed width: with large text the caption wraps instead of
        // pushing the join code out of the card.
        child: SizedBox(
          width: 114,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // A QR code must stay dark-on-white to scan reliably,
              // also in the dark theme.
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.statusColors.outline),
                ),
                child: QrImageView(
                  data: joinCode,
                  version: QrVersions.auto,
                  size: 112,
                  padding: const EdgeInsets.all(8),
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.open_in_full,
                    size: 14,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      UiText.scanToJoin,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
