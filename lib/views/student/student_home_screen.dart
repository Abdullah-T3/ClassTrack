import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../viewmodels/student_home_view_model.dart';
import '../routes.dart';
import '../shared/system_screens.dart';
import '../ui_text.dart';
import '../widgets/attendance_widgets.dart';
import '../widgets/class_card.dart';
import '../widgets/common.dart';
import '../widgets/countdown_ring.dart';
import '../widgets/formatters.dart';
import '../widgets/session_banner.dart';
import '../widgets/status_chip.dart';

/// D1. Student home: enrolled classes, the animated "Session active" banner
/// and the "Join class" button.
class StudentHomeScreen extends StatelessWidget {
  const StudentHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<StudentHomeViewModel>();
    final student = vm.student;
    final bannerSession = vm.bannerSession;
    final error = vm.errorMessage;

    final banner = SessionBannerSwitcher(
      bannerId: bannerSession?.id,
      banner: bannerSession == null
          ? null
          : SessionBanner(
              title: UiText.sessionActive,
              className: bannerSession.className,
              modeLabel: UiText.modeLabel(bannerSession.mode),
              expiryTime: bannerSession.expiryTime,
              total: bannerSession.duration,
              // Straight to the punch-in or the quiz screen.
              onTap: () =>
                  AppRoutes.openSession(context, bannerSession, student),
            ),
    );

    final Widget body;
    if (!vm.hasLoaded) {
      body = ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: const [SkeletonList()],
      );
    } else if (vm.classes.isEmpty && error != null) {
      body = ErrorView(detail: error);
    } else if (vm.classes.isEmpty) {
      body = EmptyState(
        message: UiText.noClassesStudent,
        actionLabel: UiText.joinClass,
        onAction: () => AppRoutes.openJoinClass(context, student),
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.sm,
          AppSpacing.screen,
          104,
        ),
        children: [
          banner,
          for (final classRoom in vm.classes)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _classCard(context, vm, classRoom),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(UiText.myClasses),
        actions: [
          IconButton(
            key: const Key('historyButton'),
            tooltip: UiText.attendanceHistory,
            icon: const Icon(Icons.history),
            onPressed: () => AppRoutes.openHistory(context, student),
          ),
          ProfileAction(
            firstName: student.firstName,
            initials: student.initials,
            tooltip: UiText.profile,
            onTap: () => AppRoutes.openProfile(context),
          ),
        ],
      ),
      // Hidden while the list is empty: the empty state has its own button.
      floatingActionButton: vm.classes.isEmpty
          ? null
          : FloatingActionButton.extended(
              key: const Key('joinClassButton'),
              onPressed: () => AppRoutes.openJoinClass(context, student),
              icon: const Icon(Icons.add),
              label: const Text(UiText.joinClass),
            ),
      body: Column(
        children: [
          // TODO(main-session): no "offline" flag on StudentHomeViewModel;
          // the strip only shows when a stream reports the failure.
          OfflineStrip(
            visible: error == AppStrings.noInternet,
            message: AppStrings.noInternet,
          ),
          Expanded(child: body),
        ],
      ),
    );
  }

  Widget _classCard(
    BuildContext context,
    StudentHomeViewModel vm,
    ClassRoom classRoom,
  ) {
    final active = vm.activeSessionFor(classRoom.id);
    final last = vm.lastRecordFor(classRoom.id);
    final theme = Theme.of(context);

    Widget? trailing;
    Widget? footer;
    if (active != null) {
      // A session is running: "Active" chip and a compact countdown.
      trailing = const StatusChip(
        kind: StatusKind.active,
        label: UiText.active,
      );
      footer = CountdownRing(
        expiryTime: active.expiryTime,
        total: active.duration,
        size: CountdownRingSize.pill,
      );
    } else if (last != null) {
      // Otherwise the last result, for example "Present · Mon 14 Dec".
      trailing = AttendanceChip(status: last.status);
      footer = Text(formatDate(last.time), style: theme.textTheme.bodySmall);
    }

    return ClassCard(
      key: ValueKey('class-${classRoom.id}'),
      name: classRoom.name,
      subtitle: classRoom.teacherName,
      trailing: trailing,
      footer: footer,
      onTap: () => AppRoutes.openStudentClass(context, classRoom, vm.student),
    );
  }
}
