import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../repositories/repositories.dart';
import '../services/attendance_service.dart';
import '../services/server_clock.dart';
import '../viewmodels/class_detail_view_model.dart';
import '../viewmodels/dashboard_view_model.dart';
import '../viewmodels/history_view_model.dart';
import '../viewmodels/join_class_view_model.dart';
import '../viewmodels/punch_in_view_model.dart';
import '../viewmodels/quiz_editor_view_model.dart';
import '../viewmodels/quiz_view_model.dart';
import '../viewmodels/session_view_model.dart';
import '../viewmodels/student_class_view_model.dart';
import '../viewmodels/teacher_home_view_model.dart';
import 'auth/sign_up_screen.dart';
import 'shared/profile_screen.dart';
import 'shared/system_screens.dart';
import 'student/attendance_history_screen.dart';
import 'student/join_class_screen.dart';
import 'student/punch_in_screen.dart';
import 'student/quiz_screen.dart';
import 'student/scan_qr_screen.dart';
import 'student/student_class_detail_screen.dart';
import 'teacher/create_class_sheet.dart';
import 'teacher/live_dashboard_screen.dart';
import 'teacher/quiz_editor_screen.dart';
import 'teacher/session_results_screen.dart';
import 'teacher/start_session_sheet.dart';
import 'teacher/teacher_class_detail_screen.dart';

/// Every navigation step of the app, in one place.
///
/// This is also where each screen gets its ViewModel (MVVM, FR9): the
/// ViewModel is created with `ChangeNotifierProvider(create: ...)` when the
/// route is pushed, and its repositories are read from the providers that
/// `main.dart` placed above the app and passed into its constructor
/// (constructor dependency injection). Screens never build a repository.
abstract final class AppRoutes {
  static MaterialPageRoute<T> _page<T>(Widget child) =>
      MaterialPageRoute<T>(builder: (_) => child);

  // ------------------------------------------------------------ shared ----

  static Future<void> openSignUp(BuildContext context) =>
      Navigator.of(context).push(_page<void>(const SignUpScreen()));

  static Future<void> openProfile(BuildContext context) =>
      Navigator.of(context).push(_page<void>(const ProfileScreen()));

  /// Explains the location permission. True when the user taps Continue.
  static Future<bool> showLocationRationale(BuildContext context) async {
    final accepted = await Navigator.of(
      context,
    ).push(_page<bool>(const PermissionRationaleScreen.location()));
    return accepted ?? false;
  }

  /// Explains the camera permission. True when the user taps Continue.
  static Future<bool> showCameraRationale(BuildContext context) async {
    final accepted = await Navigator.of(
      context,
    ).push(_page<bool>(const PermissionRationaleScreen.camera()));
    return accepted ?? false;
  }

  // ----------------------------------------------------------- teacher ----

  /// "New class" sheet. Returns the class when the teacher taps
  /// "Open class". The sheet is a separate route, so the home ViewModel is
  /// handed to it with `.value`.
  static Future<ClassRoom?> showCreateClass(
    BuildContext context,
    TeacherHomeViewModel vm,
  ) {
    vm.clearError();
    return showModalBottomSheet<ClassRoom>(
      context: context,
      isScrollControlled: true,
      builder: (_) => ChangeNotifierProvider<TeacherHomeViewModel>.value(
        value: vm,
        child: const CreateClassSheet(),
      ),
    );
  }

  static Future<void> openTeacherClass(
    BuildContext context,
    ClassRoom classRoom,
  ) {
    return Navigator.of(context).push(
      _page<void>(
        ChangeNotifierProvider<ClassDetailViewModel>(
          create: (_) => ClassDetailViewModel(
            context.read<ClassRepository>(),
            context.read<QuizRepository>(),
            context.read<SessionRepository>(),
            classRoom: classRoom,
            clock: context.read<ServerClock?>()?.now,
          ),
          child: const TeacherClassDetailScreen(),
        ),
      ),
    );
  }

  static Future<void> openQrFullScreen(
    BuildContext context,
    ClassRoom classRoom,
  ) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => QrFullScreen(classRoom: classRoom),
      ),
    );
  }

  /// Returns true when the quiz was saved.
  static Future<bool?> openQuizEditor(
    BuildContext context,
    ClassRoom classRoom,
  ) {
    return Navigator.of(context).push(
      _page<bool>(
        ChangeNotifierProvider<QuizEditorViewModel>(
          create: (_) => QuizEditorViewModel(
            context.read<QuizRepository>(),
            classRoom: classRoom,
          ),
          child: const QuizEditorScreen(),
        ),
      ),
    );
  }

  /// "Start attendance session" sheet. Returns the created session.
  static Future<AttendanceSession?> showStartSession(
    BuildContext context,
    ClassRoom classRoom,
  ) {
    return showModalBottomSheet<AttendanceSession>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ChangeNotifierProvider<SessionViewModel>(
        create: (_) => SessionViewModel(
          context.read<SessionRepository>(),
          context.read<LocationRepository>(),
          context.read<QuizRepository>(),
          classRoom: classRoom,
          clock: context.read<ServerClock?>()?.now,
        ),
        child: const StartSessionSheet(),
      ),
    );
  }

  static DashboardViewModel _dashboardViewModel(
    BuildContext context,
    AttendanceSession session,
  ) {
    return DashboardViewModel(
      context.read<SessionRepository>(),
      context.read<AttendanceRepository>(),
      context.read<ClassRepository>(),
      context.read<QuizRepository>(),
      session: session,
      share: context.read<ShareRepository>(),
      clock: context.read<ServerClock?>()?.now,
    );
  }

  /// The live dashboard of a running session.
  static Future<void> openDashboard(
    BuildContext context,
    AttendanceSession session,
  ) {
    return Navigator.of(context).push(
      _page<void>(
        ChangeNotifierProvider<DashboardViewModel>(
          create: (_) => _dashboardViewModel(context, session),
          child: const LiveDashboardScreen(),
        ),
      ),
    );
  }

  /// The results of a finished session. With [replace] the results take the
  /// place of the dashboard, so Back returns to the class.
  static Future<void> openResults(
    BuildContext context,
    AttendanceSession session, {
    bool replace = false,
  }) {
    final route = _page<void>(
      ChangeNotifierProvider<DashboardViewModel>(
        create: (_) => _dashboardViewModel(context, session),
        child: const SessionResultsScreen(),
      ),
    );
    final navigator = Navigator.of(context);
    return replace ? navigator.pushReplacement(route) : navigator.push(route);
  }

  // ----------------------------------------------------------- student ----

  static Future<void> openJoinClass(BuildContext context, AppUser student) {
    return Navigator.of(context).push(
      _page<void>(
        ChangeNotifierProvider<JoinClassViewModel>(
          create: (_) => JoinClassViewModel(
            context.read<ClassRepository>(),
            context.read<QrScanRepository>(),
            context.read<ImageSourceRepository>(),
            student: student,
          ),
          child: const JoinClassScreen(),
        ),
      ),
    );
  }

  /// The QR scanner shares the ViewModel of the "Join a class" screen.
  static Future<void> openScanQr(BuildContext context, JoinClassViewModel vm) {
    vm
      ..clearError()
      ..resetScan();
    return Navigator.of(context).push(
      _page<void>(
        ChangeNotifierProvider<JoinClassViewModel>.value(
          value: vm,
          child: const ScanQrScreen(),
        ),
      ),
    );
  }

  static Future<void> openStudentClass(
    BuildContext context,
    ClassRoom classRoom,
    AppUser student,
  ) {
    return Navigator.of(context).push(
      _page<void>(
        ChangeNotifierProvider<StudentClassViewModel>(
          create: (_) => StudentClassViewModel(
            context.read<SessionRepository>(),
            context.read<AttendanceRepository>(),
            classRoom: classRoom,
            student: student,
            clock: context.read<ServerClock?>()?.now,
          ),
          child: const StudentClassDetailScreen(),
        ),
      ),
    );
  }

  /// Opens the right screen for a session: the quiz for Mode 2, otherwise
  /// the punch-in screen.
  static Future<void> openSession(
    BuildContext context,
    AttendanceSession session,
    AppUser student,
  ) {
    final Widget screen = session.isQuiz
        ? ChangeNotifierProvider<QuizViewModel>(
            create: (_) => QuizViewModel(
              context.read<AttendanceService>(),
              context.read<LocationRepository>(),
              context.read<QuizRepository>(),
              session: session,
              student: student,
              clock: context.read<ServerClock?>()?.now,
            ),
            child: const QuizScreen(),
          )
        : ChangeNotifierProvider<PunchInViewModel>(
            create: (_) => PunchInViewModel(
              context.read<AttendanceService>(),
              context.read<LocationRepository>(),
              session: session,
              student: student,
              clock: context.read<ServerClock?>()?.now,
            ),
            child: const PunchInScreen(),
          );
    return Navigator.of(context).push(_page<void>(screen));
  }

  /// The attendance history, optionally filtered to one class.
  static Future<void> openHistory(
    BuildContext context,
    AppUser student, {
    String? classId,
  }) {
    return Navigator.of(context).push(
      _page<void>(
        ChangeNotifierProvider<HistoryViewModel>(
          create: (_) {
            final vm = HistoryViewModel(
              context.read<AttendanceRepository>(),
              context.read<ClassRepository>(),
              student: student,
            );
            if (classId != null) vm.setClassFilter(classId);
            return vm;
          },
          child: const AttendanceHistoryScreen(),
        ),
      ),
    );
  }
}
