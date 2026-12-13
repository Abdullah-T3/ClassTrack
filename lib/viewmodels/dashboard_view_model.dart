import 'dart:async';

import '../core/attendance_csv.dart';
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
    ShareRepository? share,
    Clock? clock,
  }) : _session = session,
       _share = share,
       _clock = clock ?? DateTime.now {
    _listen();
    _loadQuiz();
  }

  final SessionRepository _sessions;
  final AttendanceRepository _attendance;
  final ClassRepository _classes;
  final QuizRepository _quizzes;
  final ShareRepository? _share;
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
    final all = _allRows;
    if (_filter == null) return all;
    return all.where((row) {
      // After the session, a student without a record counts as absent.
      final status = row.status ?? (isRunning ? null : AttendanceStatus.absent);
      return status == _filter;
    }).toList();
  }

  /// Every enrolled student, ignoring the filter.
  List<AttendanceRow> get _allRows {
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
    return result;
  }

  // ---- Quiz results (Mode 2) ----

  /// A record's score out of 5. Students submit answers only (they never see
  /// the answer key), so the score is the saved one or, until it is saved,
  /// calculated here from the key. Null for records without answers.
  int? scoreFor(AttendanceRecord record) {
    if (record.quizScore != null) return record.quizScore;
    final key = _quiz?.correctAnswers;
    final answers = record.answers;
    if (key == null || answers == null) return null;
    return calculateScore(answers, key);
  }

  /// The score shown on a results row, or null.
  int? scoreForRow(AttendanceRow row) {
    final record = row.record;
    return record == null ? null : scoreFor(record);
  }

  List<int> get _scores => [for (final record in _records) ?scoreFor(record)];

  /// Quiz answers that have a score here but not yet in Firestore.
  bool get _hasUnsavedScores =>
      _session.isQuiz &&
      _quiz?.correctAnswers != null &&
      _records.any(
        (r) => r.quizScore == null && !r.isAbsent && scoreFor(r) != null,
      );

  bool get hasQuizResults => _session.isQuiz && _scores.isNotEmpty;

  /// Average score out of 5, or null when nobody submitted.
  double? get averageScore {
    final scores = _scores;
    if (scores.isEmpty) return null;
    return scores.fold<int>(0, (total, s) => total + s) / scores.length;
  }

  /// How many students got 0, 1, 2, 3, 4 and 5 (six values).
  List<int> get scoreDistribution {
    final counts = List<int>.filled(quizQuestionCount + 1, 0);
    for (final score in _scores) {
      counts[score.clamp(0, quizQuestionCount)]++;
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
      // The teacher's copy includes the answer key, used to score answers.
      _quiz = await _quizzes.getQuizWithAnswers(quizId);
      notifyListeners();
      unawaited(_finalizeIfNeeded());
    } catch (_) {
      // Scores are stored on the records, so results still show.
    }
  }

  // ---- Teacher override ----

  /// Shortest reason accepted for a manual change (the rules check it too).
  static const minReasonLength = 3;
  static const maxReasonLength = 200;

  /// True once the session is over and its results are saved: from then
  /// on the teacher may change statuses by hand.
  bool get canChangeStatuses => _session.closed && !isRunning && !_isFinalizing;

  /// True when this student's status can be changed (they have a record).
  bool canOverride(AttendanceRow row) =>
      canChangeStatuses && row.record != null;

  /// The statuses a teacher can choose by hand.
  static const overrideChoices = [
    AttendanceStatus.present,
    AttendanceStatus.absent,
  ];

  /// The status the "Change status" sheet starts on: most changes mark a
  /// student present, and a present student is most likely being corrected
  /// to absent.
  static AttendanceStatus suggestedOverride(AttendanceRecord record) =>
      record.isPresent ? AttendanceStatus.absent : AttendanceStatus.present;

  static bool isValidReason(String reason) {
    final length = reason.trim().length;
    return length >= minReasonLength && length <= maxReasonLength;
  }

  /// True when [status] and [reason] make a change that can be saved.
  static bool canSaveOverride(
    AttendanceRecord record,
    AttendanceStatus status,
    String reason,
  ) => status != record.status && isValidReason(reason);

  /// Changes a student's status by hand with a reason, then updates the
  /// session's counts. Returns true when saved.
  Future<bool> overrideStatus(
    AttendanceRecord record,
    AttendanceStatus status,
    String reason,
  ) async {
    final text = reason.trim();
    if (!canChangeStatuses || !canSaveOverride(record, status, text)) {
      return false;
    }
    setError(null);
    setLoading(true);
    try {
      await _attendance.overrideStatus(
        record: record,
        status: status,
        reason: text,
      );
      _records = [
        for (final r in _records)
          r.id == record.id
              ? r.copyWith(
                  status: status,
                  overrideReason: text,
                  originalStatus: r.originalStatus ?? r.status,
                )
              : r,
      ];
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
        presentCount: present,
        rejectedCount: rejected,
        totalCount: total,
      );
      return true;
    } catch (error) {
      setError(messageFor(error));
      return false;
    } finally {
      setLoading(false);
    }
  }

  // ---- Export ----

  bool _isExporting = false;

  /// True while the CSV file is being prepared and shared.
  bool get isExporting => _isExporting;

  /// The results can be exported once the session is over and saved.
  bool get canExport => _share != null && canChangeStatuses;

  /// Every enrolled student with their final status, for the CSV file.
  /// Sorted by name, whatever filter is on screen.
  List<AttendanceExportRow> get exportRows => [
    for (final row
        in _allRows.toList()
          ..sort((a, b) => a.studentName.compareTo(b.studentName)))
      AttendanceExportRow(
        studentName: row.studentName,
        studentNumber: row.studentNumber,
        status: row.status ?? AttendanceStatus.absent,
        record: row.record,
        score: scoreForRow(row),
      ),
  ];

  /// Builds the CSV file of this session and opens the share sheet.
  /// Returns true when the file was shared.
  Future<bool> exportCsv() async {
    final share = _share;
    if (share == null || !canExport || _isExporting) return false;
    _isExporting = true;
    setError(null);
    try {
      return await share.shareTextFile(
        fileName: AttendanceCsv.fileName(_session),
        mimeType: 'text/csv',
        content: AttendanceCsv.build(_session, exportRows),
        subject: '${_session.className} attendance',
      );
    } catch (error) {
      setError(messageFor(error));
      return false;
    } finally {
      _isExporting = false;
      notifyListeners();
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

  /// Saves the score of every quiz attempt that does not have one yet, so
  /// students see their score in their history. The answer key must have
  /// loaded; if it has not, the scores are saved the next time a dashboard
  /// for this session closes it.
  Future<void> _saveQuizScores() async {
    if (!_session.isQuiz || _isSavingScores) return;
    _isSavingScores = true;
    try {
      if (_quiz?.correctAnswers == null) await _loadQuiz();
      final scores = <String, int>{
        for (final record in _records)
          if (record.quizScore == null && !record.isAbsent)
            record.id: ?scoreFor(record),
      };
      if (scores.isNotEmpty) await _attendance.saveQuizScores(scores);
    } finally {
      _isSavingScores = false;
    }
  }

  bool _isSavingScores = false;

  /// After the session ends, write an `absent` record for every enrolled
  /// student without a record, then store the final counts on the session.
  /// Runs once: `closed` is set at the end and checked at the start.
  Future<void> _finalizeIfNeeded() async {
    if (_session.closed && !isRunning && hasLoaded && _hasUnsavedScores) {
      // Closed earlier without the scores (for example the answer key had
      // not loaded yet): save them now that this teacher views the session.
      try {
        await _saveQuizScores();
      } catch (error) {
        setError(messageFor(error));
      }
      return;
    }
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
          // Dated when the session ended, not when this app closed it, so
          // the student's history stays in session order.
          time: _session.expiryTime,
        );
      }
      await _saveQuizScores();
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
