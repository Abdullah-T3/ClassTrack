/// Handwritten fake repositories for the tests.
///
/// Each fake implements the same abstract class as the real Firebase /
/// Geolocator / ML Kit repository, but keeps its data in memory. Because the
/// ViewModels receive repositories through their constructors, a test can
/// hand them a fake and run in milliseconds with no device, no emulator, no
/// network and no Firebase project.
library;

import 'dart:async';

import 'package:classtrack/core/attendance_logic.dart';
import 'package:classtrack/core/failures.dart';
import 'package:classtrack/models/models.dart';
import 'package:classtrack/repositories/repositories.dart';

// ----------------------------------------------------------- attendance ----

class FakeAttendanceRepository implements AttendanceRepository {
  /// Saved records by document ID ("{sessionId}_{studentId}").
  final Map<String, AttendanceRecord> records = {};

  /// When set, [submitRecord] throws it (simulates the backend refusing).
  AppFailure? submitFailure;

  /// How many times [submitRecord] was called.
  int submitCalls = 0;

  final _changes = StreamController<void>.broadcast();

  /// Adds a record as if it had been saved earlier.
  void seed(AttendanceRecord record) {
    records[record.id] = record;
    _changes.add(null);
  }

  @override
  Future<AttendanceRecord?> getRecord({
    required String sessionId,
    required String studentId,
  }) async {
    return records[recordIdFor(sessionId, studentId)];
  }

  @override
  Future<void> submitRecord(AttendanceRecord record) async {
    submitCalls++;
    final failure = submitFailure;
    if (failure != null) throw failure;
    // Same rule as the backend: one record per student per session.
    if (records.containsKey(record.id)) {
      throw const AppFailure(FailureType.alreadyRecorded);
    }
    records[record.id] = record;
    _changes.add(null);
  }

  /// Scores saved by the teacher's app, by record ID.
  final Map<String, int> savedScores = {};

  @override
  Future<void> saveQuizScores(Map<String, int> scoresByRecordId) async {
    savedScores.addAll(scoresByRecordId);
    for (final entry in scoresByRecordId.entries) {
      final r = records[entry.key];
      if (r == null) continue;
      records[entry.key] = AttendanceRecord(
        sessionId: r.sessionId,
        classId: r.classId,
        teacherId: r.teacherId,
        studentId: r.studentId,
        studentName: r.studentName,
        studentNumber: r.studentNumber,
        time: r.time,
        status: r.status,
        mode: r.mode,
        location: r.location,
        distance: r.distance,
        accuracy: r.accuracy,
        isMocked: r.isMocked,
        quizScore: entry.value,
        answers: r.answers,
      );
    }
    _changes.add(null);
  }

  /// Status changes made by the teacher, in order.
  final List<String> overrides = [];

  @override
  Future<void> overrideStatus({
    required AttendanceRecord record,
    required AttendanceStatus status,
    required String reason,
  }) async {
    overrides.add('${record.id}:${status.name}:$reason');
    records[record.id] = record.copyWith(
      status: status,
      overrideReason: reason,
      originalStatus: record.originalStatus ?? record.status,
    );
    _changes.add(null);
  }

  Stream<List<AttendanceRecord>> _watch(
    bool Function(AttendanceRecord) test,
  ) async* {
    yield records.values.where(test).toList();
    yield* _changes.stream.map((_) => records.values.where(test).toList());
  }

  @override
  Stream<List<AttendanceRecord>> watchSessionRecords({
    required String sessionId,
    required String teacherId,
  }) {
    return _watch((r) => r.sessionId == sessionId);
  }

  @override
  Stream<List<AttendanceRecord>> watchStudentRecords(String studentId) {
    return _watch((r) => r.studentId == studentId);
  }

  @override
  Future<void> markAbsent({
    required AttendanceSession session,
    required List<Enrollment> absentees,
    required DateTime time,
  }) async {
    for (final student in absentees) {
      final record = AttendanceRecord(
        sessionId: session.id,
        classId: session.classId,
        teacherId: session.teacherId,
        studentId: student.studentId,
        studentName: student.studentName,
        studentNumber: student.studentNumber,
        time: time,
        status: AttendanceStatus.absent,
        mode: session.mode,
      );
      records[record.id] = record;
    }
    _changes.add(null);
  }
}

// ------------------------------------------------------------- location ----

class FakeLocationRepository implements LocationRepository {
  FakeLocationRepository({this.fix, this.failure});

  /// The position to return.
  LocationFix? fix;

  /// When set, [getCurrentLocation] throws it (permission denied, GPS off...).
  AppFailure? failure;

  int calls = 0;
  bool openedAppSettings = false;
  bool openedLocationSettings = false;

  @override
  Future<LocationFix> getCurrentLocation() async {
    calls++;
    final failure = this.failure;
    if (failure != null) throw failure;
    return fix!;
  }

  @override
  Future<void> openAppSettings() async => openedAppSettings = true;

  @override
  Future<void> openLocationSettings() async => openedLocationSettings = true;
}

// --------------------------------------------------------- connectivity ----

class FakeConnectivityRepository implements ConnectivityRepository {
  FakeConnectivityRepository({this.online = true});

  bool online;

  @override
  Future<bool> isOnline() async => online;
}

// ------------------------------------------------------------- sessions ----

class FakeSessionRepository implements SessionRepository {
  final Map<String, AttendanceSession> sessions = {};
  AppFailure? createFailure;
  int _nextId = 1;

  final _changes = StreamController<void>.broadcast();

  void seed(AttendanceSession session) {
    sessions[session.id] = session;
    _changes.add(null);
  }

  @override
  Future<AttendanceSession> createSession({
    required ClassRoom classRoom,
    required SessionMode mode,
    required LocationFix location,
    required double radius,
    required DateTime startTime,
    String? quizId,
  }) async {
    final failure = createFailure;
    if (failure != null) throw failure;
    final session = AttendanceSession(
      id: 'session${_nextId++}',
      classId: classRoom.id,
      className: classRoom.name,
      teacherId: classRoom.teacherId,
      mode: mode,
      quizId: quizId,
      location: location,
      radius: radius,
      startTime: startTime,
      expiryTime: expiryFor(startTime),
    );
    seed(session);
    return session;
  }

  @override
  Stream<AttendanceSession?> watchSession(String sessionId) async* {
    yield sessions[sessionId];
    yield* _changes.stream.map((_) => sessions[sessionId]);
  }

  List<AttendanceSession> _forClasses(List<String> classIds) {
    return sessions.values.where((s) => classIds.contains(s.classId)).toList()
      ..sort((a, b) => b.startTime.compareTo(a.startTime));
  }

  @override
  Stream<List<AttendanceSession>> watchSessionsForClasses(
    List<String> classIds,
  ) async* {
    yield _forClasses(classIds);
    yield* _changes.stream.map((_) => _forClasses(classIds));
  }

  @override
  Future<void> endSession(String sessionId, DateTime now) async {
    final session = sessions[sessionId];
    if (session == null) return;
    seed(session.copyWith(expiryTime: now));
  }

  @override
  Future<void> closeSession({
    required String sessionId,
    required int presentCount,
    required int rejectedCount,
    required int totalCount,
  }) async {
    final session = sessions[sessionId];
    if (session == null) return;
    seed(
      session.copyWith(
        closed: true,
        presentCount: presentCount,
        rejectedCount: rejectedCount,
        totalCount: totalCount,
      ),
    );
  }
}

// ---------------------------------------------------------------- share ----

class FakeShareRepository implements ShareRepository {
  final List<({String fileName, String mimeType, String content})> shared = [];

  /// What [shareTextFile] returns (false = the user closed the sheet).
  bool result = true;

  @override
  Future<bool> shareTextFile({
    required String fileName,
    required String mimeType,
    required String content,
    String? subject,
  }) async {
    shared.add((fileName: fileName, mimeType: mimeType, content: content));
    return result;
  }
}

// ----------------------------------------------------------------- quiz ----

class FakeQuizRepository implements QuizRepository {
  final Map<String, Quiz> quizzes = {};
  int saveCalls = 0;

  /// Like Firestore: students get the questions without the answer key.
  @override
  Future<Quiz?> getQuizForClass(String classId) async => getQuiz(classId);

  @override
  Future<Quiz?> getQuiz(String quizId) async {
    final quiz = quizzes[quizId];
    if (quiz == null) return null;
    return Quiz(
      id: quiz.id,
      classId: quiz.classId,
      teacherId: quiz.teacherId,
      title: quiz.title,
      questions: [
        for (final q in quiz.questions)
          QuizQuestion(text: q.text, options: q.options),
      ],
    );
  }

  @override
  Future<Quiz?> getQuizWithAnswers(String quizId) async => quizzes[quizId];

  @override
  Future<void> saveQuiz(Quiz quiz) async {
    saveCalls++;
    quizzes[quiz.id] = quiz;
  }
}

// -------------------------------------------------------------- classes ----

class FakeClassRepository implements ClassRepository {
  final Map<String, ClassRoom> classes = {};
  final List<Enrollment> enrollments = [];
  int _nextId = 1;

  final _changes = StreamController<void>.broadcast();

  void seedClass(ClassRoom classRoom) {
    classes[classRoom.id] = classRoom;
    _changes.add(null);
  }

  void seedEnrollment(Enrollment enrollment) {
    enrollments.add(enrollment);
    _changes.add(null);
  }

  @override
  Future<ClassRoom> createClass({
    required String name,
    required AppUser teacher,
  }) async {
    final id = 'class${_nextId++}';
    final classRoom = ClassRoom(
      id: id,
      name: name,
      teacherId: teacher.uid,
      teacherName: teacher.name,
      joinCode: 'CODE${id.hashCode % 90 + 10}',
      createdAt: DateTime(2026, 12, 14),
    );
    seedClass(classRoom);
    return classRoom;
  }

  Stream<T> _watch<T>(T Function() read) async* {
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  @override
  Stream<List<ClassRoom>> watchTeacherClasses(String teacherId) {
    return _watch(
      () => classes.values.where((c) => c.teacherId == teacherId).toList(),
    );
  }

  @override
  Stream<List<ClassRoom>> watchStudentClasses(String studentId) {
    return _watch(() {
      final ids = enrollments
          .where((e) => e.studentId == studentId)
          .map((e) => e.classId)
          .toSet();
      return classes.values.where((c) => ids.contains(c.id)).toList();
    });
  }

  @override
  Future<ClassRoom?> findByJoinCode(String joinCode) async {
    for (final classRoom in classes.values) {
      if (classRoom.joinCode == joinCode) return classRoom;
    }
    return null;
  }

  @override
  Future<ClassRoom> joinClass({
    required String joinCode,
    required AppUser student,
  }) async {
    final classRoom = await findByJoinCode(joinCode);
    if (classRoom == null) {
      throw const AppFailure(FailureType.classNotFound);
    }
    final already = enrollments.any(
      (e) => e.classId == classRoom.id && e.studentId == student.uid,
    );
    if (already) throw const AppFailure(FailureType.alreadyEnrolled);
    seedEnrollment(
      Enrollment(
        classId: classRoom.id,
        teacherId: classRoom.teacherId,
        studentId: student.uid,
        studentName: student.name,
        studentNumber: student.studentNumber ?? '',
        joinedAt: DateTime(2026, 12, 14),
      ),
    );
    return classRoom;
  }

  @override
  Stream<List<Enrollment>> watchEnrollments({
    required String classId,
    required String teacherId,
  }) {
    return _watch(
      () => enrollments.where((e) => e.classId == classId).toList(),
    );
  }

  @override
  Stream<List<Enrollment>> watchTeacherEnrollments(String teacherId) {
    return _watch(
      () => enrollments.where((e) => e.teacherId == teacherId).toList(),
    );
  }
}

// ----------------------------------------------------------------- auth ----

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.currentUser});

  /// The user who is "signed in" when the app starts, or null.
  AppUser? currentUser;

  /// The account that [signIn] accepts.
  AppUser? account;
  String accountPassword = 'secret1';

  int signInCalls = 0;
  int signUpCalls = 0;

  final _changes = StreamController<AppUser?>.broadcast();

  @override
  Stream<AppUser?> authState() async* {
    yield currentUser;
    yield* _changes.stream;
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    final account = this.account;
    if (account == null ||
        account.email != email ||
        password != accountPassword) {
      throw const AppFailure(FailureType.wrongCredentials);
    }
    currentUser = account;
    _changes.add(account);
    return account;
  }

  @override
  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? studentNumber,
  }) async {
    signUpCalls++;
    final user = AppUser(
      uid: 'new-user',
      name: name,
      email: email,
      role: role,
      studentNumber: studentNumber,
    );
    currentUser = user;
    _changes.add(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    currentUser = null;
    _changes.add(null);
  }
}

// ------------------------------------------------------- local settings ----

class FakeSettingsRepository implements SettingsRepository {
  bool? darkMode;
  String? lastClassId;

  @override
  Future<bool?> getDarkMode() async => darkMode;

  @override
  Future<void> setDarkMode(bool value) async => darkMode = value;

  @override
  Future<String?> getLastClassId() async => lastClassId;

  @override
  Future<void> setLastClassId(String classId) async => lastClassId = classId;
}

class FakeSecureStorageRepository implements SecureStorageRepository {
  String? lastEmail;

  @override
  Future<String?> getLastEmail() async => lastEmail;

  @override
  Future<void> setLastEmail(String email) async => lastEmail = email;
}

// ------------------------------------------------------- AI: QR scanning ----

class FakeQrScanRepository implements QrScanRepository {
  FakeQrScanRepository({this.value, this.latencyMs = 80});

  /// The text "read" from the image. Null means no QR code was found.
  String? value;
  int latencyMs;
  int calls = 0;

  @override
  Future<QrScanResult> scan(String imagePath) async {
    calls++;
    final value = this.value;
    if (value == null) throw const AppFailure(FailureType.noQrFound);
    return QrScanResult(value: value, latencyMs: latencyMs);
  }
}

class FakeImageSourceRepository implements ImageSourceRepository {
  FakeImageSourceRepository({this.path = 'photo.jpg'});

  /// Null simulates the user cancelling the picker.
  String? path;

  @override
  Future<String?> pickImage({required bool fromCamera}) async => path;
}
