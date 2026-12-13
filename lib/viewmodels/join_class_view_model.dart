import '../core/failures.dart';
import '../core/strings.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'base_view_model.dart';

/// The states of the "Scan QR code" screen (the AI feature).
enum ScanStatus {
  /// Nothing scanned yet: show "Take photo" and "Choose from gallery".
  idle,

  /// The on-device model is reading the image.
  processing,

  /// A join code was read and its class was found.
  found,

  /// No QR code in the image, or no class has that code.
  failed,
}

/// Joining a class by typing the code or by scanning its QR code with the
/// on-device ML Kit barcode model (P6).
class JoinClassViewModel extends BaseViewModel {
  JoinClassViewModel(
    this._classes,
    this._scanner,
    this._images, {
    required this.student,
  });

  static const int codeLength = 6;

  final ClassRepository _classes;
  final QrScanRepository _scanner;
  final ImageSourceRepository _images;
  final AppUser student;

  // ---- Typing the code ----

  String _code = '';
  String get code => _code;
  bool get canJoin => !isLoading && _code.length == codeLength;

  void setCode(String value) {
    _code = normalizeCode(value);
    setError(null);
  }

  /// Join codes are stored in capitals without spaces.
  static String normalizeCode(String value) =>
      value.replaceAll(RegExp(r'\s'), '').toUpperCase();

  /// Enrols the student with the typed code. Returns the class on success.
  Future<ClassRoom?> joinByCode() => _join(_code);

  // ---- Scanning the code ----

  ScanStatus _scanStatus = ScanStatus.idle;
  String? _imagePath;
  String? _scannedCode;
  ClassRoom? _scannedClass;
  int? _latencyMs;
  String? _scanError;
  final List<int> _latencies = [];

  ScanStatus get scanStatus => _scanStatus;

  /// The photo being scanned (shown as the input in the UI).
  String? get imagePath => _imagePath;

  /// The text the model read from the QR code.
  String? get scannedCode => _scannedCode;

  /// The class that owns [scannedCode].
  ClassRoom? get scannedClass => _scannedClass;

  /// How long the model took for the last scan, in milliseconds.
  int? get latencyMs => _latencyMs;

  /// Latency of every scan since the screen opened. Used to fill the
  /// "AI latency over 10 runs" table in the report.
  List<int> get latencies => List.unmodifiable(_latencies);

  String? get scanError => _scanError;

  /// Takes or picks a photo, then runs the model on it.
  Future<void> scan({required bool fromCamera}) async {
    _scanError = null;
    try {
      final path = await _images.pickImage(fromCamera: fromCamera);
      if (path == null) return; // The user cancelled.
      _imagePath = path;
      _scannedCode = null;
      _scannedClass = null;
      _latencyMs = null;
      _scanStatus = ScanStatus.processing;
      notifyListeners();

      final result = await _scanner.scan(path);
      _latencyMs = result.latencyMs;
      _latencies.add(result.latencyMs);
      _scannedCode = normalizeCode(result.value);

      final classRoom = await _classes.findByJoinCode(_scannedCode!);
      if (classRoom == null) {
        _scanError = AppStrings.classNotFound;
        _scanStatus = ScanStatus.failed;
      } else {
        _scannedClass = classRoom;
        _scanStatus = ScanStatus.found;
      }
    } on AppFailure catch (failure) {
      _scanError = failure.message;
      _scanStatus = ScanStatus.failed;
    } catch (_) {
      _scanError = AppStrings.somethingWentWrong;
      _scanStatus = ScanStatus.failed;
    }
    notifyListeners();
  }

  /// Enrols the student in the scanned class. Returns the class on success.
  Future<ClassRoom?> joinScanned() {
    final code = _scannedCode;
    if (code == null) return Future.value();
    return _join(code);
  }

  /// "Scan again".
  void resetScan() {
    _scanStatus = ScanStatus.idle;
    _imagePath = null;
    _scannedCode = null;
    _scannedClass = null;
    _latencyMs = null;
    _scanError = null;
    notifyListeners();
  }

  Future<ClassRoom?> _join(String joinCode) async {
    setError(null);
    setLoading(true);
    try {
      return await _classes.joinClass(joinCode: joinCode, student: student);
    } catch (error) {
      setError(messageFor(error));
      return null;
    } finally {
      setLoading(false);
    }
  }
}
