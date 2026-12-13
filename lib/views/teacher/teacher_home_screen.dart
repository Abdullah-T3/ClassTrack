import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../viewmodels/teacher_home_view_model.dart';
import '../routes.dart';
import '../shared/system_screens.dart';
import '../ui_text.dart';
import '../widgets/class_card.dart';
import '../widgets/common.dart';
import '../widgets/session_banner.dart';
import '../widgets/status_chip.dart';

/// C1. Teacher home: the list of classes, the "Session active" banner and
/// the "New class" button.
class TeacherHomeScreen extends StatelessWidget {
  const TeacherHomeScreen({super.key});

  Future<void> _createClass(BuildContext context) async {
    final vm = context.read<TeacherHomeViewModel>();
    final created = await AppRoutes.showCreateClass(context, vm);
    if (created != null && context.mounted) {
      await AppRoutes.openTeacherClass(context, created);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<TeacherHomeViewModel>();
    final teacher = vm.teacher;
    final active = vm.activeSession;
    final error = vm.errorMessage;

    final banner = SessionBannerSwitcher(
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
        message: UiText.noClassesTeacher,
        actionLabel: UiText.newClass,
        onAction: () => _createClass(context),
      );
    } else {
      body = ListView(
        // Bottom padding keeps the last card clear of the floating button.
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
              child: ClassCard(
                key: ValueKey('class-${classRoom.id}'),
                name: classRoom.name,
                subtitle: UiText.studentCount(vm.studentCount(classRoom.id)),
                joinCode: classRoom.joinCode,
                trailing: vm.activeSessionFor(classRoom.id) == null
                    ? null
                    : const StatusChip(
                        kind: StatusKind.active,
                        label: UiText.active,
                      ),
                onTap: () => AppRoutes.openTeacherClass(context, classRoom),
              ),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(UiText.myClasses),
        actions: [
          ProfileAction(
            firstName: teacher.firstName,
            initials: teacher.initials,
            tooltip: UiText.profile,
            onTap: () => AppRoutes.openProfile(context),
          ),
        ],
      ),
      // Hidden while the list is empty: the empty state has its own button.
      floatingActionButton: vm.classes.isEmpty
          ? null
          : FloatingActionButton.extended(
              key: const Key('newClassButton'),
              onPressed: () => _createClass(context),
              icon: const Icon(Icons.add),
              label: const Text(UiText.newClass),
            ),
      body: Column(
        children: [
          // TODO(main-session): the home ViewModels do not expose an
          // "offline" flag, so the strip only appears when a stream reports
          // the no-internet failure.
          OfflineStrip(
            visible: error == AppStrings.noInternet,
            message: AppStrings.noInternet,
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}
