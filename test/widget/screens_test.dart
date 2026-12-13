import 'package:classtrack/app.dart';
import 'package:classtrack/core/failures.dart';
import 'package:classtrack/core/strings.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/models/models.dart';
import 'package:classtrack/repositories/repositories.dart';
import 'package:classtrack/services/attendance_service.dart';
import 'package:classtrack/viewmodels/auth_view_model.dart';
import 'package:classtrack/viewmodels/dashboard_view_model.dart';
import 'package:classtrack/viewmodels/punch_in_view_model.dart';
import 'package:classtrack/viewmodels/quiz_view_model.dart';
import 'package:classtrack/viewmodels/settings_view_model.dart';
import 'package:classtrack/views/auth/sign_in_screen.dart';
import 'package:classtrack/views/student/punch_in_screen.dart';
import 'package:classtrack/views/student/quiz_screen.dart';
import 'package:classtrack/views/student/student_home_screen.dart';
import 'package:classtrack/views/teacher/live_dashboard_screen.dart';
import 'package:classtrack/views/teacher/session_results_screen.dart';
import 'package:classtrack/views/teacher/teacher_home_screen.dart';
import 'package:classtrack/views/widgets/buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../fakes/fakes.dart';
import '../fakes/test_data.dart';

/// Widget tests: real screens, real ViewModels, fake repositories.
///
/// The screens read their ViewModel with `provider`, so each test builds the
/// ViewModel with fakes and places it above the screen. No Firebase, GPS or
/// network is touched.
///
/// The countdown ring and the pulsing dots animate for as long as they are
/// on screen, so these tests advance time with `pump(duration)` instead of
/// `pumpAndSettle()`, which would wait for the animations to end.
void main() {
  /// Lets fake futures complete and animations move forward.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
  }

  /// Shows [child] in a phone-sized app with the ClassTrack theme.
  Future<void> pumpScreen(
    WidgetTester tester, {
    required List<SingleChildWidget> providers,
    required Widget child,
  }) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: providers,
        child: MaterialApp(theme: AppTheme.light(), home: child),
      ),
    );
    await settle(tester);
  }

  /// A session that started ten seconds ago on the real clock, because the
  /// countdown ring reads the real time.
  AttendanceSession liveSession({SessionMode mode = SessionMode.punchIn}) =>
      testSession(
        mode: mode,
        startTime: DateTime.now().subtract(const Duration(seconds: 10)),
      );

  // ------------------------------------------------------------ Mode 1 ----

  group('PUNCH IN screen (Mode 1)', () {
    late FakeAttendanceRepository attendance;
    late FakeLocationRepository location;

    setUp(() {
      attendance = FakeAttendanceRepository();
      location = FakeLocationRepository(fix: fixAt(12));
    });

    Future<void> pumpPunchIn(
      WidgetTester tester, {
      AttendanceSession? session,
    }) {
      return pumpScreen(
        tester,
        providers: [
          ChangeNotifierProvider<PunchInViewModel>(
            create: (_) => PunchInViewModel(
              AttendanceService(attendance, FakeConnectivityRepository()),
              location,
              session: session ?? liveSession(),
              student: testStudent,
            ),
          ),
        ],
        child: const PunchInScreen(),
      );
    }

    testWidgets(
      'W1: shows "Outside allowed area" when the attempt is rejected',
      (tester) async {
        location.fix = fixAt(64); // 64 m from the teacher, radius is 25 m.
        await pumpPunchIn(tester);
        expect(find.text('Outside allowed area'), findsNothing);

        await tester.tap(find.byKey(const Key('punchButton')));
        await settle(tester);

        expect(find.text('Outside allowed area'), findsOneWidget);
        expect(
          attendance.records.values.single.status,
          AttendanceStatus.rejected,
        );
      },
    );

    testWidgets(
      'W2: shows "Attendance recorded" when the attempt is accepted',
      (tester) async {
        await pumpPunchIn(tester);

        await tester.tap(find.byKey(const Key('punchButton')));
        await settle(tester);

        expect(find.text('Attendance recorded'), findsOneWidget);
        expect(
          attendance.records.values.single.status,
          AttendanceStatus.present,
        );
      },
    );

    testWidgets('W3: an expired session shows "Session expired" and the button '
        'does nothing', (tester) async {
      final expired = testSession(
        startTime: DateTime.now().subtract(const Duration(minutes: 5)),
      );
      await pumpPunchIn(tester, session: expired);

      expect(find.text('Session expired'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('punchButton')),
        warnIfMissed: false,
      );
      await settle(tester);

      expect(attendance.submitCalls, 0);
      expect(attendance.records, isEmpty);
    });

    testWidgets('a second tap shows the result once and saves one record', (
      tester,
    ) async {
      await pumpPunchIn(tester);

      await tester.tap(find.byKey(const Key('punchButton')));
      await settle(tester);
      await tester.tap(
        find.byKey(const Key('punchButton')),
        warnIfMissed: false,
      );
      await settle(tester);

      expect(attendance.records, hasLength(1));
      expect(find.text('Attendance recorded'), findsOneWidget);
    });

    testWidgets('a refused location permission shows the reason and a button', (
      tester,
    ) async {
      location.failure = const AppFailure(FailureType.permissionDenied);
      await pumpPunchIn(tester);

      expect(find.text(AppStrings.permissionNeeded), findsOneWidget);
      expect(attendance.submitCalls, 0);
    });
  });

  // ------------------------------------------------------------ Mode 2 ----

  group('Quiz screen (Mode 2)', () {
    late FakeAttendanceRepository attendance;

    setUp(() => attendance = FakeAttendanceRepository());

    Future<void> pumpQuiz(WidgetTester tester) {
      final quizzes = FakeQuizRepository()..quizzes[testQuiz.id] = testQuiz;
      return pumpScreen(
        tester,
        providers: [
          ChangeNotifierProvider<QuizViewModel>(
            create: (_) => QuizViewModel(
              AttendanceService(attendance, FakeConnectivityRepository()),
              FakeLocationRepository(fix: fixAt(12)),
              quizzes,
              session: liveSession(mode: SessionMode.quiz),
              student: testStudent,
            ),
          ),
        ],
        child: const QuizScreen(),
      );
    }

    bool submitEnabled(WidgetTester tester) {
      final button = tester.widget<PrimaryButton>(
        find.byKey(const Key('submitQuizButton')),
      );
      return button.onPressed != null;
    }

    testWidgets(
      'W4: the quiz cannot be submitted until all 5 questions are answered',
      (tester) async {
        await pumpQuiz(tester);

        // Answer questions 1 to 4 and move to the last one.
        for (var question = 0; question < 4; question++) {
          await tester.tap(find.byKey(const Key('option-0')));
          await settle(tester);
          await tester.tap(find.byKey(const Key('quizNextButton')));
          await settle(tester);
        }

        // Four of five answered: Submit is there but disabled, with the reason.
        expect(submitEnabled(tester), isFalse);
        expect(find.text('Answer all 5 questions to submit'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('submitQuizButton')),
          warnIfMissed: false,
        );
        await settle(tester);
        expect(attendance.records, isEmpty);

        // Answer the fifth: Submit becomes enabled and the reason disappears.
        await tester.tap(find.byKey(const Key('option-0')));
        await settle(tester);
        expect(submitEnabled(tester), isTrue);
        expect(find.text('Answer all 5 questions to submit'), findsNothing);
      },
    );

    testWidgets('submitting all five answers saves them, score pending', (
      tester,
    ) async {
      await pumpQuiz(tester);
      for (var question = 0; question < 5; question++) {
        await tester.tap(find.byKey(const Key('option-0')));
        await settle(tester);
        if (question < 4) {
          await tester.tap(find.byKey(const Key('quizNextButton')));
          await settle(tester);
        }
      }

      await tester.tap(find.byKey(const Key('submitQuizButton')));
      await settle(tester);
      // Confirm the "Submit your answers?" dialog.
      await tester.tap(find.byKey(const Key('confirmDialogButton')));
      await settle(tester);

      final record = attendance.records.values.single;
      expect(record.status, AttendanceStatus.present);
      // The phone has no answer key: answers are saved, the score is not.
      expect(record.quizScore, isNull);
      expect(record.answers, [0, 0, 0, 0, 0]);
      expect(find.byKey(const Key('scorePendingText')), findsOneWidget);
    });
  });

  // ------------------------------------------------ Teacher override ----

  group('Session results (teacher override)', () {
    testWidgets('an absent student is changed to present with a reason', (
      tester,
    ) async {
      // A session that ended long ago and was already closed.
      final session = testSession(
        startTime: testNow.subtract(const Duration(hours: 1)),
      ).copyWith(closed: true);
      final attendance = FakeAttendanceRepository()
        ..seed(
          testRecord(
            studentId: 's1',
            name: 'Amal Hassan',
            status: AttendanceStatus.absent,
          ),
        );

      await pumpScreen(
        tester,
        providers: [
          ChangeNotifierProvider<DashboardViewModel>(
            create: (_) => DashboardViewModel(
              FakeSessionRepository()..seed(session),
              attendance,
              FakeClassRepository()
                ..seedClass(testClass)
                ..seedEnrollment(
                  testEnrollment(studentId: 's1', name: 'Amal Hassan'),
                ),
              FakeQuizRepository(),
              session: session,
              clock: () => testNow,
            ),
          ),
        ],
        child: const SessionResultsScreen(),
      );

      await tester.tap(find.text('Amal Hassan'));
      await settle(tester);
      expect(find.text('Change status'), findsOneWidget);

      // No reason yet: the button stays disabled.
      Finder save() => find.byKey(const Key('saveOverrideButton'));
      expect(tester.widget<PrimaryButton>(save()).onPressed, isNull);

      await tester.tap(find.text('GPS problem'));
      await settle(tester);
      await tester.tap(save());
      await settle(tester);

      expect(attendance.overrides, ['session1_s1:present:GPS problem']);
      expect(find.text('Changed by teacher: GPS problem'), findsOneWidget);
      expect(find.text('Status updated'), findsOneWidget);
    });

    testWidgets('the export button shares a CSV of the session', (
      tester,
    ) async {
      final session = testSession(
        startTime: testNow.subtract(const Duration(hours: 1)),
      ).copyWith(closed: true);
      final share = FakeShareRepository();
      await pumpScreen(
        tester,
        providers: [
          ChangeNotifierProvider<DashboardViewModel>(
            create: (_) => DashboardViewModel(
              FakeSessionRepository()..seed(session),
              FakeAttendanceRepository()
                ..seed(testRecord(studentId: 's1', name: 'Amal Hassan')),
              FakeClassRepository()
                ..seedClass(testClass)
                ..seedEnrollment(
                  testEnrollment(studentId: 's1', name: 'Amal Hassan'),
                ),
              FakeQuizRepository(),
              session: session,
              share: share,
              clock: () => testNow,
            ),
          ),
        ],
        child: const SessionResultsScreen(),
      );

      await tester.tap(find.byKey(const Key('exportCsvButton')));
      await settle(tester);

      expect(share.shared.single.content, contains('Amal Hassan,'));
    });
  });

  // ----------------------------------------------------------- Sign in ----

  group('Sign in screen', () {
    testWidgets(
      'W5: empty fields show validation messages and nothing is sent',
      (tester) async {
        final auth = FakeAuthRepository();
        await pumpScreen(
          tester,
          providers: [
            ChangeNotifierProvider<AuthViewModel>(
              create: (_) => AuthViewModel(auth, FakeSecureStorageRepository()),
            ),
          ],
          child: const SignInScreen(),
        );

        await tester.tap(find.byKey(const Key('signInButton')));
        await settle(tester);

        expect(find.text('Enter your email'), findsOneWidget);
        expect(find.text('Enter your password'), findsOneWidget);
        expect(auth.signInCalls, 0);
      },
    );

    testWidgets('wrong credentials show "Wrong email or password"', (
      tester,
    ) async {
      final auth = FakeAuthRepository()..account = testStudent;
      await pumpScreen(
        tester,
        providers: [
          ChangeNotifierProvider<AuthViewModel>(
            create: (_) => AuthViewModel(auth, FakeSecureStorageRepository()),
          ),
        ],
        child: const SignInScreen(),
      );

      await tester.enterText(
        find.byKey(const Key('emailField')),
        testStudent.email,
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('passwordField')),
          matching: find.byType(EditableText),
        ),
        'not-the-password',
      );
      await tester.tap(find.byKey(const Key('signInButton')));
      await settle(tester);

      expect(auth.signInCalls, 1);
      expect(find.text(AppStrings.wrongCredentials), findsOneWidget);
    });
  });

  // --------------------------------------------------- Teacher dashboard ----

  group('Teacher live dashboard', () {
    testWidgets('W6: shows each student from the stream and the counters', (
      tester,
    ) async {
      final session = liveSession();
      final sessions = FakeSessionRepository()..seed(session);
      final attendance = FakeAttendanceRepository();
      final classes = FakeClassRepository()
        ..seedClass(testClass)
        ..seedEnrollment(testEnrollment(studentId: 's1', name: 'Amal Hassan'))
        ..seedEnrollment(testEnrollment(studentId: 's2', name: 'Basel Omar'))
        ..seedEnrollment(testEnrollment(studentId: 's3', name: 'Dina Samir'))
        ..seedEnrollment(testEnrollment(studentId: 's4', name: 'Farah Adel'));

      await pumpScreen(
        tester,
        providers: [
          ChangeNotifierProvider<DashboardViewModel>(
            create: (_) => DashboardViewModel(
              sessions,
              attendance,
              classes,
              FakeQuizRepository(),
              session: session,
            ),
          ),
        ],
        child: const LiveDashboardScreen(),
      );

      String counter(String key) {
        final texts = tester.widgetList<Text>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(Text),
          ),
        );
        return texts.map((t) => t.data ?? '').join(' ');
      }

      // Nobody has punched in yet.
      expect(counter('notYetCounter'), contains('4'));
      expect(find.text('Amal Hassan'), findsNothing);

      // Three students punch in; the stream pushes them to the screen.
      attendance.seed(testRecord(studentId: 's1', name: 'Amal Hassan'));
      attendance.seed(testRecord(studentId: 's2', name: 'Basel Omar'));
      attendance.seed(
        testRecord(
          studentId: 's3',
          name: 'Dina Samir',
          status: AttendanceStatus.rejected,
          distance: 64,
        ),
      );
      await settle(tester);

      expect(find.text('Amal Hassan'), findsOneWidget);
      expect(find.text('Basel Omar'), findsOneWidget);
      expect(find.text('Dina Samir'), findsOneWidget);
      expect(find.text('Farah Adel'), findsNothing);
      expect(counter('presentCounter'), contains('2'));
      expect(counter('rejectedCounter'), contains('1'));
      expect(counter('notYetCounter'), contains('1'));
    });
  });

  // ---------------------------------------------------- Role routing ----

  group('Root gate (FR1: the role opens the correct home screen)', () {
    Future<void> pumpApp(WidgetTester tester, AppUser? user) async {
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ClassRepository>(create: (_) => FakeClassRepository()),
            Provider<SessionRepository>(create: (_) => FakeSessionRepository()),
            Provider<AttendanceRepository>(
              create: (_) => FakeAttendanceRepository(),
            ),
            ChangeNotifierProvider<AuthViewModel>(
              create: (_) => AuthViewModel(
                FakeAuthRepository(currentUser: user),
                FakeSecureStorageRepository(),
              ),
            ),
            ChangeNotifierProvider<SettingsViewModel>(
              create: (_) => SettingsViewModel(FakeSettingsRepository()),
            ),
          ],
          child: const ClassTrackApp(),
        ),
      );
      await settle(tester);
    }

    testWidgets('signed out -> Sign in screen', (tester) async {
      await pumpApp(tester, null);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('a student -> Student home', (tester) async {
      await pumpApp(tester, testStudent);
      expect(find.byType(StudentHomeScreen), findsOneWidget);
      expect(find.byType(TeacherHomeScreen), findsNothing);
    });

    testWidgets('a teacher -> Teacher home', (tester) async {
      await pumpApp(tester, testTeacher);
      expect(find.byType(TeacherHomeScreen), findsOneWidget);
      expect(find.byType(StudentHomeScreen), findsNothing);
    });
  });
}
