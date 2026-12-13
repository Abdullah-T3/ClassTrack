import 'dart:async';

import '../core/attendance_logic.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'base_view_model.dart';

/// Teacher home: the list of classes, how many students each has, and which
/// class has a session running right now.
class TeacherHomeViewModel extends BaseViewModel {
  TeacherHomeViewModel(
    this._classes,
    this._sessions, {
    required this.teacher,
    Clock? clock,
  }) : _clock = clock ?? DateTime.now {
    _listen();
  }

  final ClassRepository _classes;
  final SessionRepository _sessions;
  final AppUser teacher;
  final Clock _clock;

  StreamSubscription<List<ClassRoom>>? _classSub;
  StreamSubscription<List<Enrollment>>? _enrollmentSub;
  StreamSubscription<List<AttendanceSession>>? _sessionSub;
  Timer? _ticker;

  List<ClassRoom> _classList = const [];
  List<AttendanceSession> _sessionList = const [];
  Map<String, int> _studentCounts = const {};
  bool _hasLoaded = false;
  String _activeKey = '';

  List<ClassRoom> get classes => _classList;

  /// False until the first list of classes has arrived (show skeletons).
  bool get hasLoaded => _hasLoaded;

  int studentCount(String classId) => _studentCounts[classId] ?? 0;

  /// The running session of a class, or null.
  AttendanceSession? activeSessionFor(String classId) {
    final now = _clock();
    for (final session in _sessionList) {
      if (session.classId == classId && session.isActive(now)) return session;
    }
    return null;
  }

  /// Any running session, for the banner at the top of the screen.
  AttendanceSession? get activeSession {
    final now = _clock();
    for (final session in _sessionList) {
      if (session.isActive(now)) return session;
    }
    return null;
  }

  void _listen() {
    _classSub = _classes
        .watchTeacherClasses(teacher.uid)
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
    _enrollmentSub = _classes.watchTeacherEnrollments(teacher.uid).listen((
      list,
    ) {
      final counts = <String, int>{};
      for (final enrollment in list) {
        counts[enrollment.classId] = (counts[enrollment.classId] ?? 0) + 1;
      }
      _studentCounts = counts;
      notifyListeners();
    }, onError: (Object _) {});
    // A session ends because time passes, not because data changes, so the
    // screen is refreshed once a second only when the active set changes.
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

  /// Creates a class and returns it (with its join code), or null on failure.
  Future<ClassRoom?> createClass(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    setError(null);
    setLoading(true);
    try {
      return await _classes.createClass(name: trimmed, teacher: teacher);
    } catch (error) {
      setError(messageFor(error));
      return null;
    } finally {
      setLoading(false);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _classSub?.cancel();
    _enrollmentSub?.cancel();
    _sessionSub?.cancel();
    super.dispose();
  }
}
