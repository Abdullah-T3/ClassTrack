import 'package:classtrack/core/attendance_logic.dart';
import 'package:classtrack/core/failures.dart';
import 'package:classtrack/models/models.dart';
import 'package:classtrack/services/attendance_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fakes.dart';
import '../fakes/test_data.dart';

/// AttendanceService with fake repositories: what gets saved, and when.
void main() {
  late FakeAttendanceRepository attendance;
  late FakeConnectivityRepository connectivity;
  late AttendanceService service;

  setUp(() {
    attendance = FakeAttendanceRepository();
    connectivity = FakeConnectivityRepository();
    service = AttendanceService(attendance, connectivity, clock: () => testNow);
  });

  test('an attempt inside the radius saves one present record', () async {
    final outcome = await service.submitAttempt(
      session: testSession(),
      student: testStudent,
      fix: fixAt(12),
    );

    expect(outcome.result, AttemptResult.accepted);
    expect(attendance.records, hasLength(1));
    final record = attendance.records.values.single;
    expect(record.status, AttendanceStatus.present);
    expect(record.studentId, testStudent.uid);
    expect(record.distance, closeTo(12, 0.01));
    expect(record.time, testNow);
  });

  test('one record per student: a second attempt is not saved', () async {
    final session = testSession();
    await service.submitAttempt(
      session: session,
      student: testStudent,
      fix: fixAt(12),
    );

    final second = await service.submitAttempt(
      session: session,
      student: testStudent,
      fix: fixAt(5),
    );

    expect(second.result, AttemptResult.alreadyRecorded);
    expect(attendance.records, hasLength(1));
    expect(attendance.submitCalls, 1);
  });

  test('an attempt outside the radius is saved as rejected', () async {
    final outcome = await service.submitAttempt(
      session: testSession(),
      student: testStudent,
      fix: fixAt(64),
    );

    expect(outcome.result, AttemptResult.outsideArea);
    expect(attendance.records.values.single.status, AttendanceStatus.rejected);
  });

  test('a hair inside the boundary is accepted', () async {
    final outcome = await service.submitAttempt(
      session: testSession(radius: 25),
      student: testStudent,
      // 24.999999 m: as close to the 25 m line as floating point allows.
      fix: fixAt(24.999999),
    );

    expect(outcome.result, AttemptResult.accepted);
  });

  test('an attempt after expiry saves nothing', () async {
    final expired = testSession(
      startTime: testNow.subtract(const Duration(minutes: 3)),
    );

    final outcome = await service.submitAttempt(
      session: expired,
      student: testStudent,
      fix: fixAt(12),
    );

    expect(outcome.result, AttemptResult.sessionExpired);
    expect(attendance.records, isEmpty);
  });

  test('a mock location saves nothing', () async {
    final outcome = await service.submitAttempt(
      session: testSession(),
      student: testStudent,
      fix: fixAt(12, isMocked: true),
    );

    expect(outcome.result, AttemptResult.mockLocation);
    expect(attendance.records, isEmpty);
  });

  test('offline: throws noInternet and nothing is queued', () async {
    connectivity.online = false;

    await expectLater(
      service.submitAttempt(
        session: testSession(),
        student: testStudent,
        fix: fixAt(12),
      ),
      throwsA(
        isA<AppFailure>().having((f) => f.type, 'type', FailureType.noInternet),
      ),
    );
    expect(attendance.submitCalls, 0);
  });

  test(
    'the backend refusing a duplicate is reported as already recorded',
    () async {
      attendance.submitFailure = const AppFailure(FailureType.alreadyRecorded);

      final outcome = await service.submitAttempt(
        session: testSession(),
        student: testStudent,
        fix: fixAt(12),
      );

      expect(outcome.result, AttemptResult.alreadyRecorded);
    },
  );

  test('Mode 2: the answers are saved without a score', () async {
    // The student's phone has no answer key, so it must not score the quiz;
    // the teacher's app does that after the session.
    final outcome = await service.submitAttempt(
      session: testSession(mode: SessionMode.quiz),
      student: testStudent,
      fix: fixAt(12),
      quiz: testQuiz,
      answers: [0, 1, 2, 0, 1],
    );

    expect(outcome.result, AttemptResult.accepted);
    expect(outcome.record!.quizScore, isNull);
    expect(outcome.record!.answers, [0, 1, 2, 0, 1]);
  });
}
