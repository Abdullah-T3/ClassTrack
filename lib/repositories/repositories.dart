/// The Repository layer contracts (abstract classes).
///
/// ViewModels depend only on these interfaces and receive them through their
/// constructors (FR9). The real implementations talk to Firebase, Geolocator
/// and ML Kit; the tests use handwritten fakes that implement the same
/// interfaces. Every method reports problems by throwing an `AppFailure`.
library;

import '../models/models.dart';

// ----------------------------------------------------------------- auth ----

abstract class AuthRepository {
  /// Emits the signed-in user's profile, or null when signed out.
  Stream<AppUser?> authState();

  Future<AppUser> signIn({required String email, required String password});

  /// Creates the Firebase Auth account and the `users/{uid}` document that
  /// stores the role (FR1).
  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? studentNumber,
  });

  Future<void> signOut();
}

// -------------------------------------------------------------- classes ----

abstract class ClassRepository {
  /// Creates a class with a new six-character join code (FR2).
  Future<ClassRoom> createClass({
    required String name,
    required AppUser teacher,
  });

  Stream<List<ClassRoom>> watchTeacherClasses(String teacherId);

  /// The classes a student is enrolled in.
  Stream<List<ClassRoom>> watchStudentClasses(String studentId);

  /// Looks a class up by its join code. Returns null when none matches.
  Future<ClassRoom?> findByJoinCode(String joinCode);

  /// Enrols [student] in the class with [joinCode].
  /// Throws `classNotFound` or `alreadyEnrolled`.
  Future<ClassRoom> joinClass({
    required String joinCode,
    required AppUser student,
  });

  /// The students of one class. [teacherId] must be the class teacher.
  Stream<List<Enrollment>> watchEnrollments({
    required String classId,
    required String teacherId,
  });

  /// Every enrolment across all of a teacher's classes (for student counts).
  Stream<List<Enrollment>> watchTeacherEnrollments(String teacherId);
}

// ----------------------------------------------------------------- quiz ----

abstract class QuizRepository {
  /// The quiz prepared for a class, or null when the teacher has not made one.
  /// Questions only: the answer key is not included.
  Future<Quiz?> getQuizForClass(String classId);

  /// Same as [getQuizForClass], by quiz ID. Questions only.
  Future<Quiz?> getQuiz(String quizId);

  /// The quiz with its answer key. Only the class teacher is allowed to read
  /// the key, so only the teacher's screens call this.
  Future<Quiz?> getQuizWithAnswers(String quizId);

  /// Stores the five questions and, separately, the answer key (FR5).
  Future<void> saveQuiz(Quiz quiz);
}

// ------------------------------------------------------------- sessions ----

abstract class SessionRepository {
  /// Saves a new session with the teacher's location, the radius, startTime
  /// and expiryTime = startTime + 2 minutes (FR3).
  Future<AttendanceSession> createSession({
    required ClassRoom classRoom,
    required SessionMode mode,
    required LocationFix location,
    required double radius,
    required DateTime startTime,
    String? quizId,
  });

  /// One session, live.
  Stream<AttendanceSession?> watchSession(String sessionId);

  /// All sessions of the given classes, newest first. Callers decide which
  /// are still active by comparing `expiryTime` with the clock.
  Stream<List<AttendanceSession>> watchSessionsForClasses(
    List<String> classIds,
  );

  /// Ends a session early by moving its expiry time to [now].
  Future<void> endSession(String sessionId, DateTime now);

  /// Marks the session closed and stores the final counts.
  Future<void> closeSession({
    required String sessionId,
    required int presentCount,
    required int rejectedCount,
    required int totalCount,
  });
}

// ----------------------------------------------------------- attendance ----

abstract class AttendanceRepository {
  /// The student's record for a session, or null when there is none yet.
  Future<AttendanceRecord?> getRecord({
    required String sessionId,
    required String studentId,
  });

  /// Saves the student's single record for a session (FR6). The backend
  /// repeats the checks (FR7), so this can throw `alreadyRecorded`,
  /// `sessionExpired`, `notAllowed` or `noInternet`.
  Future<void> submitRecord(AttendanceRecord record);

  /// Live attendance list for the teacher dashboard (FR8).
  Stream<List<AttendanceRecord>> watchSessionRecords({
    required String sessionId,
    required String teacherId,
  });

  /// A student's own records, newest first.
  Stream<List<AttendanceRecord>> watchStudentRecords(String studentId);

  /// Writes an `absent` record for each of [absentees] after a session ends.
  Future<void> markAbsent({
    required AttendanceSession session,
    required List<Enrollment> absentees,
    required DateTime time,
  });

  /// Stores the scores the teacher's app calculated for quiz attempts, as a
  /// map from record ID to score. The Security Rules recheck each score
  /// against the answer key.
  Future<void> saveQuizScores(Map<String, int> scoresByRecordId);

  /// The teacher's manual change of a status after the session, for
  /// example when a student's GPS failed. The reason is stored with the
  /// record, and so is the status the system first recorded.
  Future<void> overrideStatus({
    required AttendanceRecord record,
    required AttendanceStatus status,
    required String reason,
  });
}

// ---------------------------------------------------------------- share ----

/// Hands a file to another app (email, Drive, WhatsApp...) through the
/// phone's share sheet.
abstract class ShareRepository {
  /// Returns false when the user closed the sheet without sharing.
  Future<bool> shareTextFile({
    required String fileName,
    required String mimeType,
    required String content,
    String? subject,
  });
}

// ------------------------------------------------------------- location ----

abstract class LocationRepository {
  /// Runs the permission flow and returns the current position.
  /// Throws `locationOff`, `permissionDenied`, `permissionDeniedForever`
  /// or `locationTimeout`.
  Future<LocationFix> getCurrentLocation();

  /// Opens the app's page in system Settings (for a blocked permission).
  Future<void> openAppSettings();

  /// Opens the system location settings (when GPS is switched off).
  Future<void> openLocationSettings();
}

// ------------------------------------------------------- AI: QR scanning ----

/// The result of the on-device ML Kit barcode model.
class QrScanResult {
  const QrScanResult({required this.value, required this.latencyMs});

  /// The text stored in the QR code (the class join code).
  final String value;

  /// How long the model took to read the image, in milliseconds.
  final int latencyMs;
}

/// The AI capability: reads a QR code from an image with an on-device model.
abstract class QrScanRepository {
  /// Runs the on-device model on the image. Throws `noQrFound`.
  Future<QrScanResult> scan(String imagePath);
}

/// Where the image to scan comes from. Kept separate from [QrScanRepository]
/// (interface segregation): choosing a photo and reading it are two jobs, and
/// tests can fake one without the other.
abstract class ImageSourceRepository {
  /// Lets the user take a photo or choose one. Returns the file path, or
  /// null when the user cancels.
  Future<String?> pickImage({required bool fromCamera});
}

// ------------------------------------------------------- local settings ----

/// Non-sensitive preferences (SharedPreferences).
abstract class SettingsRepository {
  /// The user's choice, or null if they never chose (follow the phone).
  Future<bool?> getDarkMode();
  Future<void> setDarkMode(bool value);

  /// The last class the user opened.
  Future<String?> getLastClassId();
  Future<void> setLastClassId(String classId);
}

/// Personal or sensitive values (flutter_secure_storage, encrypted on the
/// device). Never put these in SharedPreferences.
abstract class SecureStorageRepository {
  /// The last email used to sign in, to prefill the sign-in screen.
  Future<String?> getLastEmail();
  Future<void> setLastEmail(String email);
}

// --------------------------------------------------------- connectivity ----

abstract class ConnectivityRepository {
  /// True when the device can currently reach the internet.
  Future<bool> isOnline();
}

// ---------------------------------------------------------- server time ----

/// Reads the current time from a Google server, so the app can correct a
/// phone clock that is wrong (see `ServerClock`).
abstract class ServerTimeRepository {
  Future<DateTime> fetchServerTime();
}
