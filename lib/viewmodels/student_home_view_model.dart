import 'dart:async';

import '../core/attendance_logic.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'base_view_model.dart';

/// Student home: enrolled classes, the "Session Active" banner and the last
/// result in each class.
class StudentHomeViewModel extends BaseViewModel {
  StudentHomeViewModel(
    this._classes,
    this._sessions,
    this._attendance, {
    required this.student,
    Clock? clock,
  }) : _clock = clock ?? DateTime.now {
    _listen();
  }

  final ClassRepository _classes;
  final SessionRepository _sessions;
  final AttendanceRepository _attendance;
  final AppUser student;
  final Clock _clock;

  StreamSubscription<List<ClassRoom>>? _classSub;
  StreamSubscription<List<AttendanceSession>>? _sessionSub;
  StreamSubscription<List<AttendanceRecord>>? _recordSub;
  Timer? _ticker;

  List<ClassRoom> _classList = const [];
  List<AttendanceSession> _sessionList = const [];
  List<AttendanceRecord> _records = const [];
  bool _hasLoaded = false;
  String _activeKey = '';

  List<ClassRoom> get classes => _classList;

  /// False until the first list of classes has arrived (show skeletons).
  bool get hasLoaded => _hasLoaded;

  /// The running session of a class, or null.
  AttendanceSession? activeSessionFor(String classId) {
    final now = _clock();
    for (final session in _sessionList) {
      if (session.classId == classId && session.isActive(now)) return session;
    }
    return null;
  }

  /// The session shown in the banner: the first running session the student
  /// has not answered yet. The banner asks the student to act, so once every
  /// running session has a record it is hidden (the class card still shows
  /// the session and the result).
  AttendanceSession? get bannerSession {
    final now = _clock();
    for (final session in _sessionList) {
      if (session.isActive(now) && recordForSession(session.id) == null) {
        return session;
      }
    }
    return null;
  }

  /// The student's record for a session, or null.
  AttendanceRecord? recordForSession(String sessionId) {
    for (final record in _records) {
      if (record.sessionId == sessionId) return record;
    }
    return null;
  }

  /// The student's most recent record in a class, or null.
  AttendanceRecord? lastRecordFor(String classId) {
    for (final record in _records) {
      if (record.classId == classId) return record;
    }
    return null;
  }

  ClassRoom? classById(String classId) {
    for (final classRoom in _classList) {
      if (classRoom.id == classId) return classRoom;
    }
    return null;
  }

  void _listen() {
    _classSub = _classes
        .watchStudentClasses(student.uid)
        .listen(
          (list) {
            _classList = list;
            _hasLoaded = true;
            _listenToSessions(list.map((c) => c.id).toList());
            setError(null);
          },
          onError: (Object error) {
            _hasLoaded = true;
            setError(messageFor(error));
          },
        );
    _recordSub = _attendance.watchStudentRecords(student.uid).listen((list) {
      _records = [...list]..sort((a, b) => b.time.compareTo(a.time));
      notifyListeners();
    }, onError: (Object _) {});
    // Sessions end because time passes; refresh only when the set changes.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _checkActive());
  }

  void _listenToSessions(List<String> classIds) {
    _sessionSub?.cancel();
    if (classIds.isEmpty) {
      _sessionList = const [];
      return;
    }
    _sessionSub = _sessions.watchSessionsForClasses(classIds).listen((list) {
      _sessionList = list;
      _activeKey = _computeActiveKey();
      notifyListeners();
    }, onError: (Object _) {});
  }

  String _computeActiveKey() {
    final now = _clock();
    return _sessionList
        .where((s) => s.isActive(now))
        .map((s) => s.id)
        .join(',');
  }

  void _checkActive() {
    final key = _computeActiveKey();
    if (key != _activeKey) {
      _activeKey = key;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _classSub?.cancel();
    _sessionSub?.cancel();
    _recordSub?.cancel();
    super.dispose();
  }
}
