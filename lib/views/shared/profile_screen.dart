import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/settings_view_model.dart';
import '../ui_text.dart';
import '../widgets/common.dart';

/// B4. Profile: the user's name, role, student ID and email, the dark-mode
/// switch and Sign out.
///
/// The name and student ID are deliberately large and selectable: this
/// screen is the proof of identity in report screenshots.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _signOut(BuildContext context) async {
    final navigator = Navigator.of(context);
    final auth = context.read<AuthViewModel>();
    final confirmed = await showConfirmDialog(
      context,
      title: UiText.signOutTitle,
      message: UiText.signOutMessage,
      confirmLabel: UiText.signOut,
      cancelLabel: UiText.cancel,
      danger: true,
    );
    if (!confirmed) return;
    // Close every pushed screen first, then sign out. The root gate in
    // app.dart shows the sign-in screen as soon as the user becomes null.
    navigator.popUntil((route) => route.isFirst);
    await auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().user;
    final settings = context.watch<SettingsViewModel>();

    if (user == null) {
      // Signed out while this screen was open; the gate is taking over.
      return const Scaffold(body: SizedBox.shrink());
    }

    return Scaffold(
      appBar: AppBar(title: const Text(UiText.profile)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.sm,
            AppSpacing.screen,
            AppSpacing.xxl,
          ),
          children: [
            _IdentityCard(user: user),
            const SizedBox(height: AppSpacing.lg),
            SectionCard(
              title: UiText.preferences,
              padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.dark_mode_outlined),
                title: const Text(UiText.darkMode),
                // Shows the theme in use, which follows the phone until the
                // user flips the switch.
                value:
                    settings.darkModeChoice ??
                    Theme.of(context).brightness == Brightness.dark,
                onChanged: settings.setDarkMode,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const SectionCard(
              title: UiText.about,
              child: InfoRow(
                icon: Icons.info_outline,
                label: UiText.appVersion,
                value: UiText.appVersionValue,
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            SecondaryButton(
              key: const Key('signOutButton'),
              label: UiText.signOut,
              icon: Icons.logout,
              danger: true,
              onPressed: () => _signOut(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// Avatar, name, role badge, Student ID and email.
class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            UserAvatar(initials: user.initials, radius: 44),
            const SizedBox(height: AppSpacing.lg),
            SelectableText(
              user.name,
              key: const Key('profileName'),
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            _RoleBadge(isTeacher: user.isTeacher),
            const SizedBox(height: AppSpacing.lg),
            const Divider(),
            const SizedBox(height: AppSpacing.sm),
            if (user.isStudent)
              InfoRow(
                key: const Key('profileStudentId'),
                icon: Icons.badge_outlined,
                label: UiText.studentId,
                value: user.studentNumber ?? '–',
                emphasize: true,
              ),
            InfoRow(
              icon: Icons.mail_outline,
              label: UiText.email,
              value: user.email,
            ),
          ],
        ),
      ),
    );
  }
}

/// A pill that says "Teacher" or "Student".
class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.isTeacher});

  final bool isTeacher;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isTeacher ? Icons.co_present_outlined : Icons.school_outlined,
            size: 18,
            color: scheme.onPrimaryContainer,
          ),
          const SizedBox(width: 6),
          Text(
            isTeacher ? UiText.roleTeacher : UiText.roleStudent,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onPrimaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
