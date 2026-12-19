import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/strings.dart';
import 'core/theme/app_theme.dart';
import 'models/models.dart';
import 'repositories/repositories.dart';
import 'services/server_clock.dart';
import 'viewmodels/auth_view_model.dart';
import 'viewmodels/settings_view_model.dart';
import 'viewmodels/student_home_view_model.dart';
import 'viewmodels/teacher_home_view_model.dart';
import 'views/auth/sign_in_screen.dart';
import 'views/shared/splash_screen.dart';
import 'views/student/student_home_screen.dart';
import 'views/teacher/teacher_home_screen.dart';

/// The root widget: themes and the auth gate.
///
/// `main.dart` wraps it in the providers for the repositories,
/// [AuthViewModel] and [SettingsViewModel].
class ClassTrackApp extends StatelessWidget {
  const ClassTrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    // select: rebuild the app only when the theme choice changes.
    final themeMode = context.select<SettingsViewModel, ThemeMode>(
      (settings) => settings.themeMode,
    );
    return MaterialApp(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      showPerformanceOverlay: const bool.fromEnvironment('OVERLAY'),
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: const RootGate(),
    );
  }
}

/// Decides what the first screen is (FR1):
/// * still checking the session  -> Splash
/// * signed out                  -> Sign in
/// * signed in as a teacher      -> Teacher home
/// * signed in as a student      -> Student home
///
/// The role comes from the user's document in the `users` collection, which
/// [AuthViewModel] exposes as `user.role`.
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final user = auth.user;

    final Widget screen;
    if (auth.status == AuthStatus.unknown) {
      screen = const SplashScreen(key: ValueKey('splash'));
    } else if (auth.status == AuthStatus.signedOut || user == null) {
      screen = const SignInScreen(key: ValueKey('signIn'));
    } else if (user.role == UserRole.teacher) {
      // The key contains the uid, so signing in as someone else creates a
      // fresh ViewModel instead of reusing the previous user's data.
      screen = ChangeNotifierProvider<TeacherHomeViewModel>(
        key: ValueKey('teacher-${user.uid}'),
        create: (context) => TeacherHomeViewModel(
          context.read<ClassRepository>(),
          context.read<SessionRepository>(),
          teacher: user,
          clock: context.read<ServerClock?>()?.now,
        ),
        child: const TeacherHomeScreen(),
      );
    } else {
      screen = ChangeNotifierProvider<StudentHomeViewModel>(
        key: ValueKey('student-${user.uid}'),
        create: (context) => StudentHomeViewModel(
          context.read<ClassRepository>(),
          context.read<SessionRepository>(),
          context.read<AttendanceRepository>(),
          student: user,
          clock: context.read<ServerClock?>()?.now,
        ),
        child: const StudentHomeScreen(),
      );
    }

    // Cross-fades between splash, sign in and home.
    return AnimatedSwitcher(duration: AppDurations.banner, child: screen);
  }
}
