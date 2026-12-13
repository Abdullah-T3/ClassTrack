import 'package:classtrack/core/strings.dart';
import 'package:classtrack/models/models.dart';
import 'package:classtrack/viewmodels/auth_view_model.dart';
import 'package:classtrack/viewmodels/dashboard_view_model.dart';
import 'package:classtrack/viewmodels/join_class_view_model.dart';
import 'package:classtrack/viewmodels/quiz_editor_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fakes.dart';
import '../fakes/test_data.dart';

void main() {
  group('JoinClassViewModel (AI feature: QR scan)', () {
    late FakeClassRepository classes;
    late FakeQrScanRepository scanner;
    late FakeImageSourceRepository images;

    setUp(() {
      classes = FakeClassRepository()..seedClass(testClass);
      scanner = FakeQrScanRepository(value: 'abc234', latencyMs: 84);
      images = FakeImageSourceRepository();
    });

    JoinClassViewModel build() =>
        JoinClassViewModel(classes, scanner, images, student: testStudent);

    test('a scanned code finds its class and records the latency', () async {
      final viewModel = build();

      await viewModel.scan(fromCamera: false);

      expect(viewModel.scanStatus, ScanStatus.found);
      expect(viewModel.scannedCode, 'ABC234');
      expect(viewModel.scannedClass!.id, testClass.id);
      expect(viewModel.latencyMs, 84);
      expect(viewModel.latencies, [84]);
    });

    test('a photo without a QR code shows the failure message', () async {
      scanner.value = null;
      final viewModel = build();

      await viewModel.scan(fromCamera: true);

      expect(viewModel.scanStatus, ScanStatus.failed);
      expect(viewModel.scanError, AppStrings.noQrFound);
    });

    test('cancelling the picker changes nothing', () async {
      images.path = null;
      final viewModel = build();

      await viewModel.scan(fromCamera: true);

      expect(viewModel.scanStatus, ScanStatus.idle);
      expect(scanner.calls, 0);
    });

    test('joining with the scanned code enrols the student once', () async {
      final viewModel = build();
      await viewModel.scan(fromCamera: false);

      expect(await viewModel.joinScanned(), isNotNull);
      expect(classes.enrollments, hasLength(1));

      expect(await viewModel.joinScanned(), isNull);
      expect(viewModel.errorMessage, AppStrings.alreadyInClass);
      expect(classes.enrollments, hasLength(1));
    });

    test('a typed code that matches no class shows an error', () async {
      final viewModel = build()..setCode('zzz 999');

      expect(viewModel.code, 'ZZZ999');
      expect(viewModel.canJoin, isTrue);
      expect(await viewModel.joinByCode(), isNull);
      expect(viewModel.errorMessage, AppStrings.classNotFound);
    });
  });

  group('DashboardViewModel (teacher live list)', () {
    late FakeSessionRepository sessions;
    late FakeAttendanceRepository attendance;
    late FakeClassRepository classes;
    var now = testNow;

    setUp(() {
      now = testNow;
      sessions = FakeSessionRepository()..seed(testSession());
      attendance = FakeAttendanceRepository();
      classes = FakeClassRepository()
        ..seedClass(testClass)
        ..seedEnrollment(testEnrollment(studentId: 's1', name: 'Amal'))
        ..seedEnrollment(testEnrollment(studentId: 's2', name: 'Basel'))
        ..seedEnrollment(testEnrollment(studentId: 's3', name: 'Dina'));
    });

    DashboardViewModel build() => DashboardViewModel(
      sessions,
      attendance,
      classes,
      FakeQuizRepository(),
      session: testSession(),
      clock: () => now,
    );

    test('the counters follow the stream as students punch in', () async {
      final viewModel = build();
      await pumpEventQueue();
      expect(viewModel.totalCount, 3);
      expect(viewModel.presentCount, 0);
      expect(viewModel.notYetCount, 3);

      attendance.seed(testRecord(studentId: 's1', name: 'Amal'));
      attendance.seed(
        testRecord(
          studentId: 's2',
          name: 'Basel',
          status: AttendanceStatus.rejected,
          distance: 64,
        ),
      );
      await pumpEventQueue();

      expect(viewModel.presentCount, 1);
      expect(viewModel.rejectedCount, 1);
      expect(viewModel.notYetCount, 1);
      expect(viewModel.liveRecords, hasLength(2));
      expect(viewModel.isRunning, isTrue);
      viewModel.dispose();
    });

    test('after expiry the missing students are marked absent once', () async {
      final viewModel = build();
      attendance.seed(testRecord(studentId: 's1', name: 'Amal'));
      await pumpEventQueue();

      now = testNow.add(const Duration(minutes: 5));
      await viewModel.onTimerFinished();
      await pumpEventQueue();

      expect(viewModel.isRunning, isFalse);
      expect(viewModel.session.closed, isTrue);
      expect(viewModel.session.presentCount, 1);
      expect(viewModel.session.totalCount, 3);
      final absent = attendance.records.values
          .where((r) => r.isAbsent)
          .toList();
      expect(absent.map((r) => r.studentId), containsAll(['s2', 's3']));
      // Dated at the end of the session, not when the app closed it.
      expect(absent.first.time, viewModel.session.expiryTime);
      expect(attendance.records, hasLength(3));

      viewModel.setFilter(AttendanceStatus.absent);
      expect(viewModel.rows, hasLength(2));
      viewModel.dispose();
    });
  });

  group('DashboardViewModel (quiz scoring)', () {
    late FakeAttendanceRepository attendance;
    late FakeQuizRepository quizzes;
    var now = testNow;

    setUp(() {
      now = testNow;
      attendance = FakeAttendanceRepository();
      quizzes = FakeQuizRepository()..quizzes[testQuiz.id] = testQuiz;
    });

    DashboardViewModel build() => DashboardViewModel(
      FakeSessionRepository()..seed(testSession(mode: SessionMode.quiz)),
      attendance,
      FakeClassRepository()
        ..seedClass(testClass)
        ..seedEnrollment(testEnrollment(studentId: 's1', name: 'Amal'))
        ..seedEnrollment(testEnrollment(studentId: 's2', name: 'Basel')),
      quizzes,
      session: testSession(mode: SessionMode.quiz),
      clock: () => now,
    );

    test('the teacher scores answers from the answer key', () async {
      final viewModel = build();
      // Key is [0, 1, 2, 3, 0].
      attendance.seed(
        testRecord(studentId: 's1', name: 'Amal', answers: [0, 1, 2, 3, 0]),
      );
      attendance.seed(
        testRecord(studentId: 's2', name: 'Basel', answers: [0, 0, 0, 0, 0]),
      );
      await pumpEventQueue();

      final records = {for (final r in viewModel.liveRecords) r.studentId: r};
      expect(viewModel.scoreFor(records['s1']!), 5);
      expect(viewModel.scoreFor(records['s2']!), 2);
      expect(viewModel.averageScore, 3.5);
      viewModel.dispose();
    });

    test('when the session ends the scores are saved once', () async {
      final viewModel = build();
      attendance.seed(
        testRecord(studentId: 's1', name: 'Amal', answers: [0, 1, 2, 0, 0]),
      );
      await pumpEventQueue();

      now = testNow.add(const Duration(minutes: 5));
      await viewModel.onTimerFinished();
      await pumpEventQueue();

      expect(attendance.savedScores, {'session1_s1': 4});
      expect(attendance.records['session1_s1']!.quizScore, 4);
      // Basel never answered: absent, with no score.
      expect(attendance.records['session1_s2']!.isAbsent, isTrue);
      expect(attendance.records['session1_s2']!.quizScore, isNull);
      viewModel.dispose();
    });

    test('opening a closed session saves scores that were missed', () async {
      // The session was closed earlier without scores (e.g. the key had not
      // loaded); viewing its results must save them.
      final closed = testSession(mode: SessionMode.quiz).copyWith(closed: true);
      attendance.seed(
        testRecord(studentId: 's1', name: 'Amal', answers: [0, 1, 2, 3, 3]),
      );
      now = testNow.add(const Duration(minutes: 10));
      final viewModel = DashboardViewModel(
        FakeSessionRepository()..seed(closed),
        attendance,
        FakeClassRepository()
          ..seedClass(testClass)
          ..seedEnrollment(testEnrollment(studentId: 's1', name: 'Amal')),
        quizzes,
        session: closed,
        clock: () => now,
      );
      await pumpEventQueue();

      expect(attendance.savedScores, {'session1_s1': 4});
      viewModel.dispose();
    });

    test('students load the quiz without the answer key', () async {
      final forStudent = await quizzes.getQuiz(testQuiz.id);
      final forTeacher = await quizzes.getQuizWithAnswers(testQuiz.id);
      expect(forStudent!.hasAnswerKey, isFalse);
      expect(forStudent.correctAnswers, isNull);
      expect(forTeacher!.correctAnswers, [0, 1, 2, 3, 0]);
    });
  });

  group('DashboardViewModel (teacher override)', () {
    late FakeSessionRepository sessions;
    late FakeAttendanceRepository attendance;
    var now = testNow;

    setUp(() {
      now = testNow;
      sessions = FakeSessionRepository()..seed(testSession());
      attendance = FakeAttendanceRepository();
    });

    DashboardViewModel build() => DashboardViewModel(
      sessions,
      attendance,
      FakeClassRepository()
        ..seedClass(testClass)
        ..seedEnrollment(testEnrollment(studentId: 's1', name: 'Amal'))
        ..seedEnrollment(testEnrollment(studentId: 's2', name: 'Basel')),
      FakeQuizRepository(),
      session: testSession(),
      clock: () => now,
    );

    Future<DashboardViewModel> closedSession() async {
      final viewModel = build();
      attendance.seed(testRecord(studentId: 's1', name: 'Amal'));
      await pumpEventQueue();
      now = testNow.add(const Duration(minutes: 5));
      await viewModel.onTimerFinished();
      await pumpEventQueue();
      return viewModel;
    }

    test('no change is allowed while the session runs', () async {
      final viewModel = build();
      attendance.seed(testRecord(studentId: 's1', name: 'Amal'));
      await pumpEventQueue();
      final row = viewModel.rows.first;
      expect(viewModel.canOverride(row), isFalse);
      expect(
        await viewModel.overrideStatus(
          row.record!,
          AttendanceStatus.absent,
          'Recorded by mistake',
        ),
        isFalse,
      );
      expect(attendance.overrides, isEmpty);
      viewModel.dispose();
    });

    test('an absent student is marked present with a reason', () async {
      final viewModel = await closedSession();
      final basel = viewModel.rows.firstWhere((r) => r.studentId == 's2');
      expect(basel.status, AttendanceStatus.absent);
      expect(viewModel.canOverride(basel), isTrue);

      final saved = await viewModel.overrideStatus(
        basel.record!,
        AttendanceStatus.present,
        '  GPS problem  ',
      );

      expect(saved, isTrue);
      expect(attendance.overrides, ['session1_s2:present:GPS problem']);
      final record = attendance.records['session1_s2']!;
      expect(record.status, AttendanceStatus.present);
      expect(record.originalStatus, AttendanceStatus.absent);
      expect(record.overrideReason, 'GPS problem');
      // The session's counts follow the change.
      expect(viewModel.presentCount, 2);
      expect(viewModel.session.presentCount, 2);
      viewModel.dispose();
    });

    test('a reason shorter than 3 characters is refused', () async {
      final viewModel = await closedSession();
      final basel = viewModel.rows.firstWhere((r) => r.studentId == 's2');
      expect(DashboardViewModel.isValidReason(' ok '), isFalse);
      expect(
        await viewModel.overrideStatus(
          basel.record!,
          AttendanceStatus.present,
          'ok',
        ),
        isFalse,
      );
      expect(attendance.overrides, isEmpty);
      viewModel.dispose();
    });
  });

  group('DashboardViewModel (CSV export)', () {
    test('exports every student, sorted, only after the session', () async {
      var now = testNow;
      final attendance = FakeAttendanceRepository();
      final share = FakeShareRepository();
      final viewModel = DashboardViewModel(
        FakeSessionRepository()..seed(testSession()),
        attendance,
        FakeClassRepository()
          ..seedClass(testClass)
          ..seedEnrollment(testEnrollment(studentId: 's2', name: 'Basel'))
          ..seedEnrollment(testEnrollment(studentId: 's1', name: 'Amal')),
        FakeQuizRepository(),
        session: testSession(),
        share: share,
        clock: () => now,
      );
      attendance.seed(testRecord(studentId: 's2', name: 'Basel'));
      await pumpEventQueue();

      // While the session runs there is nothing final to export.
      expect(viewModel.canExport, isFalse);
      expect(await viewModel.exportCsv(), isFalse);

      now = testNow.add(const Duration(minutes: 5));
      await viewModel.onTimerFinished();
      await pumpEventQueue();
      viewModel.setFilter(AttendanceStatus.present);

      expect(viewModel.canExport, isTrue);
      expect(await viewModel.exportCsv(), isTrue);
      final file = share.shared.single;
      expect(file.mimeType, 'text/csv');
      expect(file.fileName, endsWith('.csv'));
      final lines = file.content.trimRight().split('\r\n');
      // The filter on screen does not limit the export.
      expect(lines[lines.length - 2], startsWith('Amal,'));
      expect(lines[lines.length - 2], contains(',Absent,'));
      expect(lines.last, startsWith('Basel,'));
      expect(lines.last, contains(',Present,'));
      viewModel.dispose();
    });
  });

  group('QuizEditorViewModel', () {
    test(
      'saving is allowed only when all five questions are complete',
      () async {
        final quizzes = FakeQuizRepository();
        final viewModel = QuizEditorViewModel(quizzes, classRoom: testClass);
        await pumpEventQueue();

        viewModel.setTitle('Lecture 4');
        for (var q = 0; q < 4; q++) {
          viewModel.setQuestionText(q, 'Question $q');
          for (var o = 0; o < 4; o++) {
            viewModel.setOption(q, o, 'Option $o');
          }
          viewModel.setCorrect(q, 1);
        }
        expect(viewModel.completeCount, 4);
        expect(viewModel.canSave, isFalse);
        expect(await viewModel.save(), isFalse);
        expect(quizzes.saveCalls, 0);

        viewModel.setQuestionText(4, 'Question 4');
        for (var o = 0; o < 4; o++) {
          viewModel.setOption(4, o, 'Option $o');
        }
        viewModel.setCorrect(4, 3);

        expect(viewModel.canSave, isTrue);
        expect(await viewModel.save(), isTrue);
        expect(quizzes.quizzes[testClass.id]!.questions, hasLength(5));
        expect(viewModel.hasUnsavedChanges, isFalse);
      },
    );
  });

  group('AuthViewModel', () {
    test('form validators return the exact messages', () {
      expect(AuthViewModel.validateEmail(''), AppStrings.enterEmail);
      expect(AuthViewModel.validateEmail('abc'), AppStrings.invalidEmail);
      expect(AuthViewModel.validateEmail('a@b.com'), isNull);
      expect(AuthViewModel.validatePassword(''), AppStrings.enterPassword);
      expect(
        AuthViewModel.validateNewPassword('123'),
        AppStrings.shortPassword,
      );
      expect(
        AuthViewModel.validateConfirmPassword('abcdef', 'abcdeg'),
        AppStrings.passwordMismatch,
      );
      expect(AuthViewModel.validateName('  '), AppStrings.enterName);
    });

    test('wrong credentials show a message and stay signed out', () async {
      final auth = FakeAuthRepository()..account = testStudent;
      final viewModel = AuthViewModel(auth, FakeSecureStorageRepository());
      await pumpEventQueue();
      expect(viewModel.status, AuthStatus.signedOut);

      final ok = await viewModel.signIn(testStudent.email, 'wrong');

      expect(ok, isFalse);
      expect(viewModel.errorMessage, AppStrings.wrongCredentials);
      expect(viewModel.status, AuthStatus.signedOut);
      viewModel.dispose();
    });

    test('signing in opens the session with the stored role', () async {
      final auth = FakeAuthRepository()..account = testStudent;
      final storage = FakeSecureStorageRepository();
      final viewModel = AuthViewModel(auth, storage);
      await pumpEventQueue();

      final ok = await viewModel.signIn(testStudent.email, 'secret1');

      expect(ok, isTrue);
      expect(viewModel.status, AuthStatus.signedIn);
      expect(viewModel.user!.role, UserRole.student);
      expect(storage.lastEmail, testStudent.email);
      viewModel.dispose();
    });
  });
}
