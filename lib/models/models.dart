/// The Model layer of MVVM: plain Dart data classes.
///
/// No Flutter, Firebase or Geolocator imports here. Repositories convert
/// between these classes and Firestore documents.
library;

import '../core/attendance_logic.dart';

// ---------------------------------------------------------------- users ----

enum UserRole { teacher, student }

class AppUser {
  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.studentNumber,
  });

  final String uid;
  final String name;
  final String email;
  final UserRole role;

  /// The university student ID. Null for teachers.
  final String? studentNumber;

  bool get isTeacher => role == UserRole.teacher;
  bool get isStudent => role == UserRole.student;

  /// "Abdullah Ahmed" -> "AA", used for the avatar.
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }

  String get firstName => name.trim().split(RegExp(r'\s+')).first;
}

// -------------------------------------------------------------- classes ----

class ClassRoom {
  const ClassRoom({
    required this.id,
    required this.name,
    required this.teacherId,
    required this.teacherName,
    required this.joinCode,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String teacherId;
  final String teacherName;

  /// Six characters that a student types or scans to join.
  final String joinCode;
  final DateTime createdAt;
}

class Enrollment {
  const Enrollment({
    required this.classId,
    required this.teacherId,
    required this.studentId,
    required this.studentName,
    required this.studentNumber,
    required this.joinedAt,
  });

  final String classId;
  final String teacherId;

  /// The student's Firebase Auth uid.
  final String studentId;
  final String studentName;
  final String studentNumber;
  final DateTime joinedAt;
}

// ----------------------------------------------------------------- quiz ----

class QuizQuestion {
  const QuizQuestion({
    required this.text,
    required this.options,
    this.correctIndex,
  });

  final String text;

  /// Exactly four options (A to D).
  final List<String> options;

  /// The correct option. Only the teacher's app knows it: students load the
  /// quiz without its answer key, so for them this is null.
  final int? correctIndex;
}

class Quiz {
  const Quiz({
    required this.id,
    required this.classId,
    required this.teacherId,
    required this.title,
    required this.questions,
  });

  final String id;
  final String classId;
  final String teacherId;
  final String title;

  /// Exactly five questions.
  final List<QuizQuestion> questions;

  /// True when every question carries its correct answer (teacher only).
  bool get hasAnswerKey => questions.every((q) => q.correctIndex != null);

  /// The answer key, or null when this copy of the quiz has none.
  List<int>? get correctAnswers => hasAnswerKey
      ? [for (final question in questions) question.correctIndex!]
      : null;

  /// A copy with the answer key applied (from `quiz_keys`).
  Quiz withAnswerKey(List<int> answers) => Quiz(
    id: id,
    classId: classId,
    teacherId: teacherId,
    title: title,
    questions: [
      for (var i = 0; i < questions.length; i++)
        QuizQuestion(
          text: questions[i].text,
          options: questions[i].options,
          correctIndex: i < answers.length ? answers[i] : null,
        ),
    ],
  );
}

// ------------------------------------------------------------- location ----

/// A GPS point with the quality information the app needs.
class LocationFix {
  const LocationFix({
    required this.latitude,
    required this.longitude,
    this.accuracy = 0,
    this.isMocked = false,
  });

  final double latitude;
  final double longitude;

  /// Estimated error in metres (smaller is better).
  final double accuracy;

  /// True when Android reports that a fake GPS app produced this position.
  final bool isMocked;

  bool get isWeak => accuracy > weakAccuracyMeters;

  double distanceTo(LocationFix other) =>
      distanceInMeters(latitude, longitude, other.latitude, other.longitude);
}

// ------------------------------------------------------------- sessions ----

enum SessionMode { punchIn, quiz }

class AttendanceSession {
  const AttendanceSession({
    required this.id,
    required this.classId,
    required this.className,
    required this.teacherId,
    required this.mode,
    required this.location,
    required this.radius,
    required this.startTime,
    required this.expiryTime,
    this.quizId,
    this.closed = false,
    this.presentCount,
    this.rejectedCount,
    this.totalCount,
  });

  final String id;
  final String classId;
  final String className;
  final String teacherId;
  final SessionMode mode;

  /// The teacher's position when the session started.
  final LocationFix location;

  /// Allowed radius in metres.
  final double radius;
  final DateTime startTime;
  final DateTime expiryTime;

  /// Set for Mode 2 only.
  final String? quizId;

  /// True once the teacher's app has written the final summary.
  final bool closed;

  /// Summary written when the session closes (null while it is running).
  final int? presentCount;
  final int? rejectedCount;
  final int? totalCount;

  bool get isQuiz => mode == SessionMode.quiz;

  bool isActive(DateTime now) => !closed && isSessionActive(now, expiryTime);

  Duration remaining(DateTime now) => remainingTime(now, expiryTime);

  Duration get duration => expiryTime.difference(startTime);

  AttendanceSession copyWith({
    DateTime? expiryTime,
    bool? closed,
    int? presentCount,
    int? rejectedCount,
    int? totalCount,
  }) {
    return AttendanceSession(
      id: id,
      classId: classId,
      className: className,
      teacherId: teacherId,
      mode: mode,
      location: location,
      radius: radius,
      startTime: startTime,
      expiryTime: expiryTime ?? this.expiryTime,
      quizId: quizId,
      closed: closed ?? this.closed,
      presentCount: presentCount ?? this.presentCount,
      rejectedCount: rejectedCount ?? this.rejectedCount,
      totalCount: totalCount ?? this.totalCount,
    );
  }
}

// -------------------------------------------------------------- records ----

enum AttendanceStatus { present, rejected, absent }

class AttendanceRecord {
  const AttendanceRecord({
    required this.sessionId,
    required this.classId,
    required this.teacherId,
    required this.studentId,
    required this.studentName,
    required this.studentNumber,
    required this.time,
    required this.status,
    this.mode = SessionMode.punchIn,
    this.location,
    this.distance,
    this.accuracy,
    this.isMocked = false,
    this.quizScore,
    this.answers,
    this.overrideReason,
    this.originalStatus,
  });

  final String sessionId;
  final String classId;
  final String teacherId;

  /// The student's Firebase Auth uid.
  final String studentId;
  final String studentName;
  final String studentNumber;
  final DateTime time;
  final AttendanceStatus status;
  final SessionMode mode;

  /// Null for absent records.
  final LocationFix? location;

  /// Distance to the teacher in metres. Null for absent records.
  final double? distance;
  final double? accuracy;
  final bool isMocked;

  /// Score out of 5, Mode 2 only.
  final int? quizScore;

  /// The option the student chose for each question, Mode 2 only.
  final List<int>? answers;

  /// Why the teacher changed the status by hand, or null when the status is
  /// the one the system recorded.
  final String? overrideReason;

  /// The status the system recorded before the teacher's change.
  final AttendanceStatus? originalStatus;

  bool get isOverridden => overrideReason != null;

  AttendanceRecord copyWith({
    AttendanceStatus? status,
    int? quizScore,
    String? overrideReason,
    AttendanceStatus? originalStatus,
  }) => AttendanceRecord(
    sessionId: sessionId,
    classId: classId,
    teacherId: teacherId,
    studentId: studentId,
    studentName: studentName,
    studentNumber: studentNumber,
    time: time,
    status: status ?? this.status,
    mode: mode,
    location: location,
    distance: distance,
    accuracy: accuracy,
    isMocked: isMocked,
    quizScore: quizScore ?? this.quizScore,
    answers: answers,
    overrideReason: overrideReason ?? this.overrideReason,
    originalStatus: originalStatus ?? this.originalStatus,
  );

  /// One record per student per session.
  String get id => recordIdFor(sessionId, studentId);

  bool get isPresent => status == AttendanceStatus.present;
  bool get isRejected => status == AttendanceStatus.rejected;
  bool get isAbsent => status == AttendanceStatus.absent;
}
