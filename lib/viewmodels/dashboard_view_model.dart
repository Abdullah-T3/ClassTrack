import 'dart:async';

import '../core/attendance_logic.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'base_view_model.dart';

/// One enrolled student on the dashboard, with their record if they have one.
class AttendanceRow {
  const AttendanceRow({
    required this.studentId,
    required this.studentName,
    required this.studentNumber,
    this.record,
  });

  final String studentId;
  final String studentName;
  final String studentNumber;

  /// Null while the student has not attempted yet.
  final AttendanceRecord? record;

  /// Null means "not yet" while the session runs.
  AttendanceStatus? get status => record?.status;
}

/// ViewModel of the teacher's live dashboard and of the results screen
/// (FR8). The attendance list is a Firestore stream, so each punch-in appears
/// without refreshing.
///
/// The screen draws the countdown and must call [onTimerFinished] at zero.
class DashboardViewModel extends BaseViewModel {
  DashboardViewModel(
    this._sessions,
    this._attendance,
    this._classes,
    this._quizzes, {
    required AttendanceSession session,
    Clock? clock,
  }) : _session = session,
       _clock = clock ?? DateTime.now {
    _listen();
    _loadQuiz();
  }

  final SessionRepository _sessions;
  final AttendanceRepository _attendance;
  final ClassRepository _classes;
  final QuizRepository _quizzes;
  final Clock _clock;

  StreamSubscription<AttendanceSession?>? _sessionSub;
  StreamSubscription<List<AttendanceRecord>>? _recordSub;
  StreamSubscription<List<Enrollment>>? _studentSub;

  AttendanceSession _session;
  List<AttendanceRecord> _records = const [];
  List<Enrollment> _students = const [];
  Quiz? _quiz;
  bool _recordsLoaded = false;
  bool _studentsLoaded = false;
  bool _isFinalizing = false;
  AttendanceStatus? _filter;

  AttendanceSession get session => _session;
  Quiz? get quiz => _quiz;

  /// True while students can still check in.
  bool get isRunning => _session.isActive(_clock());

  /// True while the absent records and the summary are being written.
  bool get isFinalizing => _isFinalizing;

  bool get hasLoaded => _recordsLoaded && _studentsLoaded;

  // ---- Counters ----

  int get totalCount => _students.length;
  int get presentCount => _records.where((r) => r.isPresent).length;
  int get rejectedCount => _records.where((r) => r.isRejected).length;

  /// Enrolled students with no record yet (shown as "Not yet", and as
  /// "Absent" once the session is over).
  int get notYetCount {
    final recorded = _records.map((r) => r.studentId).toSet();
    return _students.where((s) => !recorded.contains(s.studentId)).length;
  }

  int get absentCount =>
      _records.where((r) => r.isAbsent).length + (isRunning ? 0 : notYetCount);

  // ---- Lists ----

  /// Attempts only (present and rejected), newest first, for the live list.
  List<AttendanceRecord> get liveRecords =>
      _records.where((r) => !r.isAbsent).toList();

  /// The filter chips on the results screen. Null shows everyone.
  AttendanceStatus? get filter => _filter;

  void setFilter(AttendanceStatus? value) {
    _filter = value;
    notifyListeners();
  }

  /// Every enrolled student with their status, for the results screen.
  /// Students who attempted come first (newest first), then the rest by name.
  List<AttendanceRow> get rows {
    final byStudent = {for (final r in _records) r.studentId: r};
    final result = <AttendanceRow>[];
    for (final record in _records) {
      result.add(
        AttendanceRow(
          studentId: record.studentId,
          studentName: record.studentName,
          studentNumber: record.studentNumber,
          record: record,
        ),
      );
    }
    final missing =
        _students.where((s) => !byStudent.containsKey(s.studentId)).toList()
          ..sort((a, b) => a.studentName.compareTo(b.studentName));
    for (final student in missing) {
      result.add(
        AttendanceRow(
          studentId: student.studentId,
          studentName: student.studentName,
          studentNumber: student.studentNumber,
        ),
      );
    }
    if (_filter == null) return result;
    return result.where((row) {
      // After the session, a student without a record counts as absent.
      final status = row.status ?? (isRunning ? null : AttendanceStatus.absent);
      return status == _filter;
    }).toList();
  }

  // ---- Quiz results (Mode 2, shown after the session closes) ----

  List<AttendanceRecord> get _scored =>
      _records.where((r) => r.quizScore != null).toList();

  bool get hasQuizResults => _session.isQuiz && _scored.isNotEmpty;

  /// Average score out of 5, or null when nobody submitted.
  double? get averageScore {
    final scored = _scored;
    if (scored.isEmpty) return null;
    final sum = scored.fold<int>(0, (total, r) => total + r.quizScore!);
    return sum / scored.length;
  }

  /// How many students got 0, 1, 2, 3, 4 and 5 (six values).
  List<int> get scoreDistribution {
    final counts = List<int>.filled(quizQuestionCount + 1, 0);
    for (final record in _scored) {
      final score = record.quizScore!.clamp(0, quizQuestionCount);
      counts[score]++;
    }
    return counts;
  }

  // ---- Streams ----

  void _listen() {
    _sessionSub = _sessions.watchSession(_session.id).listen((session) {
      if (session == null) return;
      _session = session;
      notifyListeners();
      _finalizeIfNeeded();
    }, onError: (Object error) => setError(messageFor(error)));
    _recordSub = _attendance
        .watchSessionRecords(
          sessionId: _session.id,
          teacherId: _session.teacherId,
        )
        .listen((list) {
          _records = [...list]..sort((a, b) => b.time.compareTo(a.time));
          _recordsLoaded = true;
          notifyListeners();
          _finalizeIfNeeded();
        }, onError: (Object error) => setError(messageFor(error)));
    _studentSub = _classes
        .watchEnrollments(
          classId: _session.classId,
          teacherId: _session.teacherId,
        )
        .listen((list) {
          _students = list;
          _studentsLoaded = true;
          notifyListeners();
          _finalizeIfNeeded();
        }, onError: (Object error) => setError(messageFor(error)));
  }

  Future<void> _loadQuiz() async {
    final quizId = _session.quizId;
    if (quizId == null) return;
    try {
      _quiz = await _quizzes.getQuiz(quizId);
      notifyListeners();
    } catch (_) {
      // Scores are stored on the records, so results still show.
    }
  }

  // ---- Closing ----

  /// "End now": moves the expiry time to now so no more attempts are accepted.
  Future<void> endNow() async {
    if (!isRunning) return;
    try {
      final now = _clock();
      await _sessions.endSession(_session.id, now);
      _session = _session.copyWith(expiryTime: now);
      notifyListeners();
      await _finalizeIfNeeded();
    } catch (error) {
      setError(messageFor(error));
    }
  }

  /// Called by the screen when the countdown reaches zero.
  Future<void> onTimerFinished() async {
    notifyListeners();
    await _finalizeIfNeeded();
  }

  /// After the session ends, write an `absent` record for every enrolled
  /// student without a record, then store the final counts on the session.
  /// Runs once: `closed` is set at the end and checked at the start.
  Future<void> _finalizeIfNeeded() async {
    if (_isFinalizing || _session.closed || isRunning || !hasLoaded) return;
    _isFinalizing = true;
    notifyListeners();
    try {
      final recorded = _records.map((r) => r.studentId).toSet();
      final absentees = _students
          .where((s) => !recorded.contains(s.studentId))
          .toList();
      if (absentees.isNotEmpty) {
        await _attendance.markAbsent(
          session: _session,
          absentees: absentees,
          time: _clock(),
        );
      }
      final present = presentCount;
      final rejected = rejectedCount;
      final total = totalCount;
      await _sessions.closeSession(
        sessionId: _session.id,
        presentCount: present,
        rejectedCount: rejected,
        totalCount: total,
      );
      _session = _session.copyWith(
        closed: true,
        presentCount: present,
        rejectedCount: rejected,
        totalCount: total,
      );
    } catch (error) {
      setError(messageFor(error));
    } finally {
      _isFinalizing = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sessionSub?.cancel();
    _recordSub?.cancel();
    _studentSub?.cancel();
    super.dispose();
  }
}
