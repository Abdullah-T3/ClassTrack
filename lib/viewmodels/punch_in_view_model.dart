import '../core/attendance_logic.dart';
import '../core/failures.dart';
import '../core/strings.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import '../services/attendance_service.dart';
import 'base_view_model.dart';

/// Every state the Mode 1 punch-in screen can be in.
enum PunchState {
  /// Waiting for the GPS position.
  locating,

  /// Position known and inside the radius. The button is enabled.
  readyInside,

  /// Position known but outside the radius. The button is still enabled.
  readyOutside,

  /// The attempt is being sent.
  submitting,

  /// Final: recorded as present.
  accepted,

  /// Final: recorded as rejected because the student was outside the radius.
  rejectedOutside,

  /// Final: the two minutes are over.
  expired,

  /// Final: this student already has a record for this session.
  alreadyRecorded,

  /// A fake GPS app produced the position. Nothing is written.
  mockLocation,

  /// Location permission was refused (the user can be asked again).
  permissionNeeded,

  /// Location permission was refused permanently (needs system Settings).
  permissionBlocked,

  /// The phone's location service is switched off.
  locationOff,

  /// No network. The user can retry while the session is still open.
  noInternet,

  /// Anything else; see `errorMessage`.
  error,
}

/// ViewModel of the student PUNCH IN screen (Mode 1, FR4).
///
/// It starts working as soon as it is created; tests can `await ready`.
/// The countdown itself is drawn by the screen, which must call
/// [onTimerFinished] when it reaches zero.
class PunchInViewModel extends BaseViewModel {
  PunchInViewModel(
    this._service,
    this._location, {
    required this.session,
    required this.student,
    Clock? clock,
  }) : _clock = clock ?? DateTime.now {
    ready = _init();
  }

  final AttendanceService _service;
  final LocationRepository _location;
  final AttendanceSession session;
  final AppUser student;
  final Clock _clock;

  /// Completes when the first check (existing record, expiry, location) ends.
  late final Future<void> ready;

  PunchState _state = PunchState.locating;
  LocationFix? _fix;
  double? _distance;
  AttendanceRecord? _record;

  PunchState get state => _state;

  /// The student's latest position, or null while locating.
  LocationFix? get fix => _fix;

  /// Distance to the teacher in metres, or null while locating.
  double? get distance => _distance;

  /// The saved record (after accepted / rejected / already recorded).
  AttendanceRecord? get record => _record;

  double get radius => session.radius;

  bool get isInside =>
      _distance != null && isWithinRadius(_distance!, session.radius);

  /// The button reacts only in the two "ready" states.
  bool get canPunch =>
      _state == PunchState.readyInside || _state == PunchState.readyOutside;

  /// True once nothing more can change for this session.
  bool get isFinal =>
      _state == PunchState.accepted ||
      _state == PunchState.rejectedOutside ||
      _state == PunchState.expired ||
      _state == PunchState.alreadyRecorded;

  /// The headline message for the current state, or null when there is none.
  String? get statusMessage {
    switch (_state) {
      case PunchState.accepted:
        return AppStrings.attendanceRecorded;
      case PunchState.rejectedOutside:
        return AppStrings.outsideAllowedArea;
      case PunchState.expired:
        return AppStrings.sessionExpired;
      case PunchState.alreadyRecorded:
        return AppStrings.alreadyRecorded;
      case PunchState.mockLocation:
        return AppStrings.mockLocation;
      case PunchState.permissionNeeded:
        return AppStrings.permissionNeeded;
      case PunchState.permissionBlocked:
        return AppStrings.permissionBlocked;
      case PunchState.locationOff:
        return AppStrings.locationOff;
      case PunchState.noInternet:
        return AppStrings.noInternet;
      case PunchState.error:
        return errorMessage ?? AppStrings.somethingWentWrong;
      case PunchState.locating:
      case PunchState.readyInside:
      case PunchState.readyOutside:
      case PunchState.submitting:
        return null;
    }
  }

  Future<void> _init() async {
    // 1. One record per student: if one exists, show it and stop.
    try {
      _record = await _service.findRecord(session, student);
    } catch (_) {
      // Not being able to read it now is not fatal; the backend still
      // refuses a second record when the student taps the button.
    }
    if (_record != null) {
      _setState(PunchState.alreadyRecorded);
      return;
    }
    // 2. The session must still be open.
    if (!session.isActive(_clock())) {
      _setState(PunchState.expired);
      return;
    }
    // 3. Find out where the student is.
    await refreshLocation();
  }

  /// Runs the permission flow and reads the position again. Also used by the
  /// "Allow location" and "Try again" buttons.
  Future<void> refreshLocation() async {
    if (isFinal || _state == PunchState.submitting) return;
    _setState(PunchState.locating);
    try {
      final fix = await _location.getCurrentLocation();
      if (isFinal) return; // The timer may have ended while waiting.
      _fix = fix;
      _distance = fix.distanceTo(session.location);
      if (!session.isActive(_clock())) {
        _setState(PunchState.expired);
      } else if (fix.isMocked) {
        _setState(PunchState.mockLocation);
      } else {
        _setState(isInside ? PunchState.readyInside : PunchState.readyOutside);
      }
    } on AppFailure catch (failure) {
      if (isFinal) return;
      _setState(_stateForLocationFailure(failure));
    } catch (error) {
      if (isFinal) return;
      setError(messageFor(error));
      _setState(PunchState.error);
    }
  }

  PunchState _stateForLocationFailure(AppFailure failure) {
    switch (failure.type) {
      case FailureType.locationOff:
        return PunchState.locationOff;
      case FailureType.permissionDenied:
        return PunchState.permissionNeeded;
      case FailureType.permissionDeniedForever:
        return PunchState.permissionBlocked;
      case FailureType.noInternet:
        return PunchState.noInternet;
      default:
        setError(failure.message);
        return PunchState.error;
    }
  }

  /// The PUNCH IN tap.
  Future<void> punchIn() async {
    final fix = _fix;
    if (!canPunch || fix == null) return;
    _setState(PunchState.submitting);
    try {
      final outcome = await _service.submitAttempt(
        session: session,
        student: student,
        fix: fix,
      );
      _distance = outcome.distance;
      _record = outcome.record ?? _record;
      switch (outcome.result) {
        case AttemptResult.accepted:
          _setState(PunchState.accepted);
        case AttemptResult.outsideArea:
          _setState(PunchState.rejectedOutside);
        case AttemptResult.sessionExpired:
          _setState(PunchState.expired);
        case AttemptResult.alreadyRecorded:
          _setState(PunchState.alreadyRecorded);
        case AttemptResult.mockLocation:
          _setState(PunchState.mockLocation);
      }
    } on AppFailure catch (failure) {
      if (failure.type == FailureType.noInternet) {
        _setState(PunchState.noInternet);
      } else {
        setError(failure.message);
        _setState(PunchState.error);
      }
    } catch (error) {
      setError(messageFor(error));
      _setState(PunchState.error);
    }
  }

  /// Called by the screen when the countdown reaches zero.
  void onTimerFinished() {
    if (isFinal) return;
    _setState(PunchState.expired);
  }

  /// Opens the right system settings page for the current problem.
  Future<void> openSettings() async {
    if (_state == PunchState.locationOff) {
      await _location.openLocationSettings();
    } else {
      await _location.openAppSettings();
    }
  }

  void _setState(PunchState value) {
    _state = value;
    notifyListeners();
  }
}
