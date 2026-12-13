import '../core/attendance_logic.dart';
import '../core/failures.dart';
import '../core/strings.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import '../services/attendance_service.dart';
import 'base_view_model.dart';

/// Where the quiz itself is.
enum QuizStatus {
  loading,
  inProgress,
  submitting,

  /// Final: saved as present (inside the radius).
  submitted,

  /// Final: saved as rejected because the student was outside the radius.
  rejectedOutside,

  /// Final: the session ended before the quiz was submitted.
  expired,

  /// Final: this student already has a record for this session.
  alreadyRecorded,

  /// The quiz could not be loaded; see `errorMessage`.
  failed,
}

/// Where the location check is. It runs next to the quiz, not before it,
/// so the student can start reading the questions immediately.
enum QuizLocationStatus { locating, ready, problem }

/// ViewModel of the Mode 2 quiz screen (FR5).
///
/// It starts working as soon as it is created; tests can `await ready`.
/// The screen draws the countdown and must call [onTimerFinished] at zero.
class QuizViewModel extends BaseViewModel {
  QuizViewModel(
    this._service,
    this._location,
    this._quizzes, {
    required this.session,
    required this.student,
    Clock? clock,
  }) : _clock = clock ?? DateTime.now {
    ready = _init();
  }

  final AttendanceService _service;
  final LocationRepository _location;
  final QuizRepository _quizzes;
  final AttendanceSession session;
  final AppUser student;
  final Clock _clock;

  late final Future<void> ready;

  QuizStatus _status = QuizStatus.loading;
  QuizLocationStatus _locationStatus = QuizLocationStatus.locating;
  AppFailure? _locationFailure;
  Quiz? _quiz;
  List<int?> _answers = List<int?>.filled(quizQuestionCount, null);
  int _currentIndex = 0;
  LocationFix? _fix;
  double? _distance;
  AttendanceRecord? _record;

  QuizStatus get status => _status;
  QuizLocationStatus get locationStatus => _locationStatus;

  /// Why the location is not available (permission, GPS off, ...).
  AppFailure? get locationFailure => _locationFailure;

  /// True when a fake GPS app produced the position; submitting is blocked.
  bool get isMockLocation => _fix?.isMocked ?? false;

  Quiz? get quiz => _quiz;
  List<QuizQuestion> get questions => _quiz?.questions ?? const [];

  /// The chosen option for each question, null when not answered yet.
  List<int?> get answers => List.unmodifiable(_answers);

  int get currentIndex => _currentIndex;
  QuizQuestion? get currentQuestion =>
      questions.isEmpty ? null : questions[_currentIndex];
  bool get isFirstQuestion => _currentIndex == 0;
  bool get isLastQuestion => _currentIndex == quizQuestionCount - 1;

  int get answeredCount => _answers.where((a) => a != null).length;
  bool get allQuestionsAnswered => allAnswered(_answers);

  double? get distance => _distance;
  double get radius => session.radius;
  bool get isInside =>
      _distance != null && isWithinRadius(_distance!, session.radius);

  /// The saved record with the score.
  AttendanceRecord? get record => _record;
  int? get score => _record?.quizScore;

  /// SUBMIT is enabled only when all five answers are chosen, the quiz is
  /// still running and a real position is known.
  bool get canSubmit =>
      _status == QuizStatus.inProgress &&
      allQuestionsAnswered &&
      _locationStatus == QuizLocationStatus.ready &&
      !isMockLocation;

  /// Why SUBMIT is disabled, or null when it is enabled.
  String? get submitHint {
    if (_status != QuizStatus.inProgress) return null;
    if (!allQuestionsAnswered) return AppStrings.answerAll;
    if (isMockLocation) return AppStrings.mockLocation;
    if (_locationStatus == QuizLocationStatus.problem) {
      return _locationFailure?.message ?? AppStrings.locationTimeout;
    }
    return null;
  }

  bool get isFinal =>
      _status == QuizStatus.submitted ||
      _status == QuizStatus.rejectedOutside ||
      _status == QuizStatus.expired ||
      _status == QuizStatus.alreadyRecorded;

  /// The headline message for a final state, or null.
  String? get statusMessage {
    switch (_status) {
      case QuizStatus.submitted:
        return AppStrings.attendanceRecorded;
      case QuizStatus.rejectedOutside:
        return AppStrings.outsideAllowedArea;
      case QuizStatus.expired:
        return AppStrings.sessionExpired;
      case QuizStatus.alreadyRecorded:
        return AppStrings.alreadyRecorded;
      case QuizStatus.failed:
        return errorMessage ?? AppStrings.somethingWentWrong;
      case QuizStatus.loading:
      case QuizStatus.inProgress:
      case QuizStatus.submitting:
        return null;
    }
  }

  Future<void> _init() async {
    try {
      _record = await _service.findRecord(session, student);
    } catch (_) {
      // The backend still refuses a second record on submit.
    }
    try {
      final quizId = session.quizId;
      _quiz = quizId == null ? null : await _quizzes.getQuiz(quizId);
    } catch (error) {
      setError(messageFor(error));
    }

    if (_record != null) {
      // Show the earlier answers so the result screen can review them.
      final saved = _record!.answers;
      if (saved != null && saved.length == quizQuestionCount) {
        _answers = [for (final a in saved) a < 0 ? null : a];
      }
      _setStatus(QuizStatus.alreadyRecorded);
      return;
    }
    if (!session.isActive(_clock())) {
      _setStatus(QuizStatus.expired);
      return;
    }
    if (_quiz == null || _quiz!.questions.length != quizQuestionCount) {
      if (errorMessage == null) setError(AppStrings.somethingWentWrong);
      _setStatus(QuizStatus.failed);
      return;
    }
    _setStatus(QuizStatus.inProgress);
    await refreshLocation();
  }

  /// Runs the permission flow and reads the position again.
  Future<void> refreshLocation() async {
    if (isFinal) return;
    _locationStatus = QuizLocationStatus.locating;
    _locationFailure = null;
    notifyListeners();
    try {
      final fix = await _location.getCurrentLocation();
      _fix = fix;
      _distance = fix.distanceTo(session.location);
      _locationStatus = QuizLocationStatus.ready;
    } on AppFailure catch (failure) {
      _locationFailure = failure;
      _locationStatus = QuizLocationStatus.problem;
    } catch (_) {
      _locationFailure = const AppFailure(FailureType.unknown);
      _locationStatus = QuizLocationStatus.problem;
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

  // ---- Answering ----

  void selectAnswer(int question, int option) {
    if (_status != QuizStatus.inProgress) return;
    _answers[question] = option;
    notifyListeners();
  }

  void goTo(int question) {
    if (question < 0 || question >= quizQuestionCount) return;
    _currentIndex = question;
    notifyListeners();
  }

  void next() => goTo(_currentIndex + 1);
  void back() => goTo(_currentIndex - 1);

  // ---- Submitting ----

  Future<void> submit() async {
    final fix = _fix;
    final quiz = _quiz;
    if (!canSubmit || fix == null || quiz == null) return;
    setError(null);
    _setStatus(QuizStatus.submitting);
    try {
      final outcome = await _service.submitAttempt(
        session: session,
        student: student,
        fix: fix,
        quiz: quiz,
        answers: _answers,
      );
      _distance = outcome.distance;
      _record = outcome.record ?? _record;
      switch (outcome.result) {
        case AttemptResult.accepted:
          _setStatus(QuizStatus.submitted);
        case AttemptResult.outsideArea:
          _setStatus(QuizStatus.rejectedOutside);
        case AttemptResult.sessionExpired:
          _setStatus(QuizStatus.expired);
        case AttemptResult.alreadyRecorded:
          _setStatus(QuizStatus.alreadyRecorded);
        case AttemptResult.mockLocation:
          // Nothing was saved; let the student fix it and try again.
          _setStatus(QuizStatus.inProgress);
      }
    } on AppFailure catch (failure) {
      // Offline or refused: stay on the quiz so the student can retry while
      // the session is still open.
      setError(failure.message);
      _setStatus(QuizStatus.inProgress);
    } catch (error) {
      setError(messageFor(error));
      _setStatus(QuizStatus.inProgress);
    }
  }

  /// Called by the screen when the countdown reaches zero.
  void onTimerFinished() {
    if (isFinal || _status == QuizStatus.submitting) return;
    _setStatus(QuizStatus.expired);
  }

  void _setStatus(QuizStatus value) {
    _status = value;
    notifyListeners();
  }
}
