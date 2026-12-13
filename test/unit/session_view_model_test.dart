import 'package:classtrack/core/attendance_logic.dart';
import 'package:classtrack/core/failures.dart';
import 'package:classtrack/models/models.dart';
import 'package:classtrack/viewmodels/session_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fakes.dart';
import '../fakes/test_data.dart';

/// SessionViewModel (teacher starts a session) with a FakeSessionRepository.
void main() {
  late FakeSessionRepository sessions;
  late FakeLocationRepository location;
  late FakeQuizRepository quizzes;

  setUp(() {
    sessions = FakeSessionRepository();
    location = FakeLocationRepository(fix: teacherFix);
    quizzes = FakeQuizRepository();
  });

  SessionViewModel build() {
    return SessionViewModel(
      sessions,
      location,
      quizzes,
      classRoom: testClass,
      clock: () => testNow,
    );
  }

  test('U12: startSession saves expiryTime = startTime + 2 minutes '
      'and isLoading goes true then false', () async {
    final viewModel = build();
    await viewModel.ready;
    final loadingValues = <bool>[];
    viewModel.addListener(() => loadingValues.add(viewModel.isLoading));

    viewModel.setRadius(40);
    final session = await viewModel.startSession();

    expect(session, isNotNull);
    expect(session!.startTime, testNow);
    expect(session.expiryTime, testNow.add(const Duration(minutes: 2)));
    expect(session.duration, sessionDuration);
    expect(session.radius, 40);
    expect(session.mode, SessionMode.punchIn);
    expect(session.location.latitude, teacherFix.latitude);
    expect(sessions.sessions, hasLength(1));

    expect(loadingValues, contains(true));
    expect(loadingValues.last, isFalse);
    expect(viewModel.isLoading, isFalse);
  });

  test(
    'the session cannot start before the teacher location is known',
    () async {
      location.failure = const AppFailure(FailureType.locationOff);
      final viewModel = build();
      await viewModel.ready;

      expect(viewModel.locationStatus, LocationStatus.failed);
      expect(viewModel.canStart, isFalse);
      expect(await viewModel.startSession(), isNull);
      expect(sessions.sessions, isEmpty);
    },
  );

  test('Quiz mode needs a quiz for the class', () async {
    final withoutQuiz = build();
    await withoutQuiz.ready;
    withoutQuiz.setMode(SessionMode.quiz);
    expect(withoutQuiz.mode, SessionMode.punchIn);
    expect(withoutQuiz.errorMessage, isNotNull);

    quizzes.quizzes[testQuiz.id] = testQuiz;
    final withQuiz = build();
    await withQuiz.ready;
    withQuiz.setMode(SessionMode.quiz);
    final session = await withQuiz.startSession();

    expect(session!.mode, SessionMode.quiz);
    expect(session.quizId, testQuiz.id);
  });

  test('the radius is kept between 10 m and 100 m', () async {
    final viewModel = build();
    await viewModel.ready;

    viewModel.setRadius(3);
    expect(viewModel.radius, SessionViewModel.minRadius);
    viewModel.setRadius(500);
    expect(viewModel.radius, SessionViewModel.maxRadius);
  });

  test('a repository error is shown as a message, not thrown', () async {
    sessions.createFailure = const AppFailure(FailureType.noInternet);
    final viewModel = build();
    await viewModel.ready;

    final session = await viewModel.startSession();

    expect(session, isNull);
    expect(viewModel.errorMessage, 'No internet connection');
    expect(viewModel.isLoading, isFalse);
  });
}
