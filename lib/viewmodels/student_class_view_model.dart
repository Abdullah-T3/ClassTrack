import 'dart:async';

import '../core/attendance_logic.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'base_view_model.dart';

/// A student's view of one class: the running session (if any) and their own
/// attendance in this class.
class StudentClassViewModel extends BaseViewModel {
  StudentClassViewModel(
    this._sessions,
    this._attendance, {
    required this.classRoom,
    required this.student,
    Clock? clock,
  }) : _clock = clock ?? DateTime.now {
    _listen();
  }

  final SessionRepository _sessions;
  final AttendanceRepository _attendance;
  final ClassRoom classRoom;
  final AppUser student;
  final Clock _clock;

  StreamSubscription<List<AttendanceSession>>? _sessionSub;
  StreamSubscription<List<AttendanceRecord>>? _recordSub;
  Timer? _ticker;

  List<AttendanceSession> _sessionList = const [];
  List<AttendanceRecord> _records = const [];
  bool _hasLoaded = false;
  bool _wasActive = false;

  bool get hasLoaded => _hasLoaded;

  /// The session running now, or null.
  AttendanceSession? get activeSession {
    final now = _clock();
    for (final session in _sessionList) {
      if (session.isActive(now)) return session;
    }
    return null;
  }

  /// The student's record for the running session, or null.
  AttendanceRecord? get activeRecord {
    final session = activeSession;
    return session == null ? null : recordForSession(session.id);
  }

  /// The student's records in this class, newest first.
  List<AttendanceRecord> get history => _records;

  AttendanceRecord? recordForSession(String sessionId) {
    for (final record in _records) {
      if (record.sessionId == sessionId) return record;
    }
    return null;
  }

  /// Sessions of this class that have ended.
  int get finishedSessionCount {
    final now = _clock();
    return _sessionList.where((s) => !s.isActive(now)).length;
  }

  int get presentCount => _records.where((r) => r.isPresent).length;

  /// 0.0 to 1.0, for the progress bar.
  double get attendanceRate {
    final total = finishedSessionCount;
    if (total == 0) return 0;
    return (presentCount / total).clamp(0.0, 1.0);
  }

  void _listen() {
    _sessionSub = _sessions
        .watchSessionsForClasses([classRoom.id])
        .listen(
          (list) {
            _sessionList = list;
            _hasLoaded = true;
            _wasActive = activeSession != null;
            notifyListeners();
          },
          onError: (Object error) {
            _hasLoaded = true;
            setError(messageFor(error));
          },
        );
    _recordSub = _attendance.watchStudentRecords(student.uid).listen((list) {
      _records = list.where((r) => r.classId == classRoom.id).toList()
        ..sort((a, b) => b.time.compareTo(a.time));
      notifyListeners();
    }, onError: (Object _) {});
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final isActive = activeSession != null;
      if (isActive != _wasActive) {
        _wasActive = isActive;
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _sessionSub?.cancel();
    _recordSub?.cancel();
    super.dispose();
  }
}
