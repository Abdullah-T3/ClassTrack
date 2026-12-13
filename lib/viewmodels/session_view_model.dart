import '../core/attendance_logic.dart';
import '../core/failures.dart';
import '../core/strings.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'base_view_model.dart';

/// Where the teacher's own GPS position is on the Start session sheet.
enum LocationStatus { idle, loading, found, failed }

/// ViewModel of the teacher's "Start attendance session" sheet (FR3).
///
/// It loads the class quiz and the teacher's position as soon as it is
/// created; tests can `await ready`.
class SessionViewModel extends BaseViewModel {
  SessionViewModel(
    this._sessions,
    this._location,
    this._quizzes, {
    required this.classRoom,
    Clock? clock,
  }) : _clock = clock ?? DateTime.now {
    ready = _init();
  }

  static const double minRadius = 10;
  static const double maxRadius = 100;
  static const double defaultRadius = 25;

  final SessionRepository _sessions;
  final LocationRepository _location;
  final QuizRepository _quizzes;
  final ClassRoom classRoom;
  final Clock _clock;

  late final Future<void> ready;

  SessionMode _mode = SessionMode.punchIn;
  double _radius = defaultRadius;
  LocationStatus _locationStatus = LocationStatus.idle;
  LocationFix? _teacherLocation;
  AppFailure? _locationFailure;
  Quiz? _quiz;
  AttendanceSession? _startedSession;

  SessionMode get mode => _mode;
  double get radius => _radius;
  Duration get duration => sessionDuration;

  LocationStatus get locationStatus => _locationStatus;

  /// The teacher's position, saved with the session.
  LocationFix? get location => _teacherLocation;

  /// Why the position could not be read (permission, GPS off, ...).
  AppFailure? get locationFailure => _locationFailure;

  /// Mode 2 can only be chosen when the class has a quiz.
  bool get hasQuiz => _quiz != null;

  /// The session that was created by [startSession].
  AttendanceSession? get startedSession => _startedSession;

  bool get canStart =>
      !isLoading &&
      _locationStatus == LocationStatus.found &&
      _teacherLocation != null &&
      (_mode == SessionMode.punchIn || hasQuiz);

  Future<void> _init() async {
    await Future.wait([_loadQuiz(), fetchLocation()]);
  }

  Future<void> _loadQuiz() async {
    try {
      _quiz = await _quizzes.getQuizForClass(classRoom.id);
      notifyListeners();
    } catch (_) {
      // Without a quiz only Mode 1 is offered.
    }
  }

  /// Reads the teacher's GPS position (also used by "Try again").
  Future<void> fetchLocation() async {
    _locationStatus = LocationStatus.loading;
    _locationFailure = null;
    notifyListeners();
    try {
      _teacherLocation = await _location.getCurrentLocation();
      _locationStatus = LocationStatus.found;
    } on AppFailure catch (failure) {
      _locationFailure = failure;
      _locationStatus = LocationStatus.failed;
    } catch (_) {
      _locationFailure = const AppFailure(FailureType.unknown);
      _locationStatus = LocationStatus.failed;
    }
    notifyListeners();
  }

  /// Opens the right system settings page for the current location problem.
  Future<void> openSettings() async {
    if (_locationFailure?.type == FailureType.locationOff) {
      await _location.openLocationSettings();
    } else {
      await _location.openAppSettings();
    }
  }

  void setMode(SessionMode value) {
    if (value == SessionMode.quiz && !hasQuiz) {
      setError(AppStrings.noQuizYet);
      return;
    }
    _mode = value;
    setError(null);
  }

  void setRadius(double value) {
    _radius = value.clamp(minRadius, maxRadius).roundToDouble();
    notifyListeners();
  }

  /// Creates the session: teacher location, radius, startTime and
  /// expiryTime = startTime + 2 minutes. Returns it, or null on failure.
  Future<AttendanceSession?> startSession() async {
    final location = _teacherLocation;
    if (!canStart || location == null) return null;
    setError(null);
    setLoading(true);
    try {
      _startedSession = await _sessions.createSession(
        classRoom: classRoom,
        mode: _mode,
        location: location,
        radius: _radius,
        startTime: _clock(),
        quizId: _mode == SessionMode.quiz ? _quiz?.id : null,
      );
      return _startedSession;
    } catch (error) {
      setError(messageFor(error));
      return null;
    } finally {
      setLoading(false);
    }
  }
}
