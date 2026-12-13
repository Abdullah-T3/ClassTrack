import '../core/attendance_logic.dart';
import '../core/failures.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';

/// What happened to one attendance attempt.
class AttemptOutcome {
  const AttemptOutcome({
    required this.result,
    required this.distance,
    this.record,
  });

  final AttemptResult result;

  /// Distance to the teacher in metres at the time of the attempt.
  final double distance;

  /// The saved record. Null when nothing was written (expired, mock location)
  /// or, for `alreadyRecorded`, when the earlier record could not be read.
  final AttendanceRecord? record;
}

/// The single place that turns "a student tapped the button" into a saved
/// attendance record.
///
/// Both Mode 1 (punch-in) and Mode 2 (quiz) use it, so the rule order, the
/// record fields and the error handling are written once (single
/// responsibility, no duplicated logic in the two ViewModels). It depends
/// only on abstract repositories (dependency inversion), which is why it can
/// be unit-tested with fakes.
class AttendanceService {
  AttendanceService(this._attendance, this._connectivity, {Clock? clock})
    : _clock = clock ?? DateTime.now;

  final AttendanceRepository _attendance;
  final ConnectivityRepository _connectivity;
  final Clock _clock;

  /// The student's existing record for [session], or null.
  Future<AttendanceRecord?> findRecord(
    AttendanceSession session,
    AppUser student,
  ) {
    return _attendance.getRecord(sessionId: session.id, studentId: student.uid);
  }

  /// Checks the attempt and saves it when the rules say it should be saved.
  ///
  /// - accepted      -> a `present` record is saved.
  /// - outsideArea   -> a `rejected` record is saved (it is the student's one
  ///                    record for this session).
  /// - sessionExpired, alreadyRecorded, mockLocation -> nothing is written.
  ///
  /// For Mode 2 pass [quiz] and [answers]; the score out of 5 is calculated
  /// and stored with the record.
  ///
  /// Throws `AppFailure(noInternet)` when the device is offline, so a
  /// punch-in is never queued and sent after the session has ended.
  Future<AttemptOutcome> submitAttempt({
    required AttendanceSession session,
    required AppUser student,
    required LocationFix fix,
    Quiz? quiz,
    List<int?>? answers,
  }) async {
    final now = _clock();
    final distance = fix.distanceTo(session.location);

    // Checks that need no network come first, so an expired session is
    // reported as expired even when the phone is offline.
    final result = evaluateAttempt(
      now: now,
      expiryTime: session.expiryTime,
      distance: distance,
      radius: session.radius,
      hasRecord: false,
      isMocked: fix.isMocked,
    );
    if (result == AttemptResult.sessionExpired ||
        result == AttemptResult.mockLocation) {
      return AttemptOutcome(result: result, distance: distance);
    }

    if (!await _connectivity.isOnline()) {
      throw const AppFailure(FailureType.noInternet);
    }

    // One record per student.
    final existing = await findRecord(session, student);
    if (existing != null) {
      return AttemptOutcome(
        result: AttemptResult.alreadyRecorded,
        distance: distance,
        record: existing,
      );
    }

    final record = AttendanceRecord(
      sessionId: session.id,
      classId: session.classId,
      teacherId: session.teacherId,
      studentId: student.uid,
      studentName: student.name,
      studentNumber: student.studentNumber ?? '',
      time: now,
      status: result == AttemptResult.accepted
          ? AttendanceStatus.present
          : AttendanceStatus.rejected,
      mode: session.mode,
      location: fix,
      distance: distance,
      accuracy: fix.accuracy,
      isMocked: fix.isMocked,
      // No score here: the student's app does not have the answer key. The
      // teacher's app scores the answers (see DashboardViewModel).
      quizScore: null,
      answers: answers == null ? null : [for (final a in answers) a ?? -1],
    );

    try {
      await _attendance.submitRecord(record);
    } on AppFailure catch (failure) {
      // The backend has the final word (FR7). If it says the session is over
      // or a record already exists, report that instead of crashing.
      if (failure.type == FailureType.alreadyRecorded) {
        return AttemptOutcome(
          result: AttemptResult.alreadyRecorded,
          distance: distance,
        );
      }
      final refusedAfterExpiry =
          failure.type == FailureType.notAllowed &&
          !isSessionActive(_clock(), session.expiryTime);
      if (failure.type == FailureType.sessionExpired || refusedAfterExpiry) {
        return AttemptOutcome(
          result: AttemptResult.sessionExpired,
          distance: distance,
        );
      }
      rethrow;
    }

    return AttemptOutcome(result: result, distance: distance, record: record);
  }
}
