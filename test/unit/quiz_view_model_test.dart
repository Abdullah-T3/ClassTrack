import 'package:classtrack/core/strings.dart';
import 'package:classtrack/models/models.dart';
import 'package:classtrack/services/attendance_service.dart';
import 'package:classtrack/viewmodels/quiz_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fakes.dart';
import '../fakes/test_data.dart';

/// QuizViewModel (Mode 2) tested with fake repositories.
void main() {
  late FakeAttendanceRepository attendance;
  late FakeLocationRepository location;
  late FakeQuizRepository quizzes;

  setUp(() {
    attendance = FakeAttendanceRepository();
    location = FakeLocationRepository(fix: fixAt(12));
    quizzes = FakeQuizRepository()..quizzes[testQuiz.id] = testQuiz;
  });

  QuizViewModel build({AttendanceSession? session}) {
    return QuizViewModel(
      AttendanceService(
        attendance,
        FakeConnectivityRepository(),
        clock: () => testNow,
      ),
      location,
      quizzes,
      session: session ?? testSession(mode: SessionMode.quiz),
      student: testStudent,
      clock: () => testNow,
    );
  }

  test('the five questions are loaded and the quiz starts', () async {
    final viewModel = build();
    await viewModel.ready;

    expect(viewModel.status, QuizStatus.inProgress);
    expect(viewModel.questions, hasLength(5));
    expect(viewModel.answeredCount, 0);
  });

  test(
    'U11: SUBMIT is disabled with four answers and enabled with five',
    () async {
      final viewModel = build();
      await viewModel.ready;

      for (var question = 0; question < 4; question++) {
        viewModel.selectAnswer(question, 0);
      }
      expect(viewModel.answeredCount, 4);
      expect(viewModel.canSubmit, isFalse);
      expect(viewModel.submitHint, AppStrings.answerAll);

      // Submitting now must do nothing.
      await viewModel.submit();
      expect(attendance.records, isEmpty);

      viewModel.selectAnswer(4, 0);
      expect(viewModel.canSubmit, isTrue);
      expect(viewModel.submitHint, isNull);
    },
  );

  test('submitting inside the radius saves present with the answers', () async {
    final viewModel = build();
    await viewModel.ready;
    // Key is [0, 1, 2, 3, 0]; these answers get 4 right.
    const answers = [0, 1, 2, 3, 2];
    for (var question = 0; question < 5; question++) {
      viewModel.selectAnswer(question, answers[question]);
    }

    await viewModel.submit();

    expect(viewModel.status, QuizStatus.submitted);
    // No score yet: it is marked by the teacher's app after the session.
    expect(viewModel.score, isNull);
    final record = attendance.records.values.single;
    expect(record.status, AttendanceStatus.present);
    expect(record.quizScore, isNull);
    expect(record.answers, answers);
  });

  test(
    'submitting outside the radius is rejected but keeps the answers',
    () async {
      location.fix = fixAt(80);
      final viewModel = build();
      await viewModel.ready;
      for (var question = 0; question < 5; question++) {
        viewModel.selectAnswer(question, question % 4);
      }

      await viewModel.submit();

      expect(viewModel.status, QuizStatus.rejectedOutside);
      expect(viewModel.statusMessage, AppStrings.outsideAllowedArea);
      expect(
        attendance.records.values.single.status,
        AttendanceStatus.rejected,
      );
      expect(attendance.records.values.single.answers, [0, 1, 2, 3, 0]);
    },
  );

  test(
    'when the countdown ends the quiz locks and cannot be submitted',
    () async {
      final viewModel = build();
      await viewModel.ready;
      for (var question = 0; question < 5; question++) {
        viewModel.selectAnswer(question, 0);
      }

      viewModel.onTimerFinished();

      expect(viewModel.status, QuizStatus.expired);
      expect(viewModel.canSubmit, isFalse);
      await viewModel.submit();
      expect(attendance.records, isEmpty);
    },
  );

  test('next and back move between the five questions only', () async {
    final viewModel = build();
    await viewModel.ready;

    viewModel.back();
    expect(viewModel.currentIndex, 0);
    for (var i = 0; i < 10; i++) {
      viewModel.next();
    }
    expect(viewModel.currentIndex, 4);
    expect(viewModel.isLastQuestion, isTrue);
  });

  test('a student who already submitted sees the earlier result', () async {
    attendance.seed(testRecord(quizScore: 4));
    final viewModel = build();
    await viewModel.ready;

    expect(viewModel.status, QuizStatus.alreadyRecorded);
    expect(viewModel.score, 4);
  });
}
