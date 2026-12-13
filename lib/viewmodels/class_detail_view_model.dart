import 'dart:async';

import '../core/attendance_logic.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'base_view_model.dart';

/// Teacher's view of one class: join code, students, the prepared quiz and
/// the list of past sessions.
class ClassDetailViewModel extends BaseViewModel {
  ClassDetailViewModel(
    this._classes,
    this._quizzes,
    this._sessions, {
    required this.classRoom,
    Clock? clock,
  }) : _clock = clock ?? DateTime.now {
    _listen();
    loadQuiz();
  }

  final ClassRepository _classes;
  final QuizRepository _quizzes;
  final SessionRepository _sessions;
  final ClassRoom classRoom;
  final Clock _clock;

  StreamSubscription<List<Enrollment>>? _studentSub;
  StreamSubscription<List<AttendanceSession>>? _sessionSub;
  Timer? _ticker;

  List<Enrollment> _students = const [];
  List<AttendanceSession> _sessionList = const [];
  Quiz? _quiz;
  bool _quizLoaded = false;
  bool _wasActive = false;

  /// Enrolled students, sorted by name.
  List<Enrollment> get students => _students;
  int get studentCount => _students.length;

  Quiz? get quiz => _quiz;
  bool get hasQuiz => _quiz != null;
  bool get quizLoaded => _quizLoaded;

  /// The session running now, or null.
  AttendanceSession? get activeSession {
    final now = _clock();
    for (final session in _sessionList) {
      if (session.isActive(now)) return session;
    }
    return null;
  }

  /// Sessions that have ended, newest first.
  List<AttendanceSession> get pastSessions {
    final now = _clock();
    return _sessionList.where((s) => !s.isActive(now)).toList();
  }

  void _listen() {
    _studentSub = _classes
        .watchEnrollments(classId: classRoom.id, teacherId: classRoom.teacherId)
        .listen((list) {
          _students = [...list]
            ..sort((a, b) => a.studentName.compareTo(b.studentName));
          notifyListeners();
        }, onError: (Object error) => setError(messageFor(error)));
    _sessionSub = _sessions.watchSessionsForClasses([classRoom.id]).listen((
      list,
    ) {
      _sessionList = list;
      _wasActive = activeSession != null;
      notifyListeners();
    }, onError: (Object error) => setError(messageFor(error)));
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final isActive = activeSession != null;
      if (isActive != _wasActive) {
        _wasActive = isActive;
        notifyListeners();
      }
    });
  }

  /// Call again after returning from the quiz editor.
  Future<void> loadQuiz() async {
    try {
      _quiz = await _quizzes.getQuizForClass(classRoom.id);
    } catch (error) {
      setError(messageFor(error));
    } finally {
      _quizLoaded = true;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _studentSub?.cancel();
    _sessionSub?.cancel();
    super.dispose();
  }
}
