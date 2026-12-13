import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/failures.dart';
import '../../models/models.dart';

/// Conversions between Firestore documents and the app's plain models, and
/// between Firebase exceptions and [AppFailure].
///
/// Keeping them here means the models stay free of Firebase imports and each
/// repository only has to describe its queries.

typedef JsonMap = Map<String, dynamic>;
typedef Doc = DocumentSnapshot<JsonMap>;

/// Collection names, in one place so a typo cannot split the data.
abstract final class Collections {
  static const users = 'users';
  static const classes = 'classes';
  static const enrollments = 'enrollments';
  static const quizzes = 'quizzes';
  static const quizKeys = 'quiz_keys';
  static const sessions = 'attendance_sessions';
  static const records = 'attendance_records';
}

/// How long a write may take before the app reports "No internet". Firestore
/// would otherwise queue it silently and send it later.
const Duration writeTimeout = Duration(seconds: 12);

// ------------------------------------------------------------- failures ----

/// Translates anything a Firebase call can throw into an [AppFailure].
AppFailure toFailure(Object error) {
  if (error is AppFailure) return error;
  if (error is TimeoutException) {
    return const AppFailure(FailureType.noInternet, 'timeout');
  }
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-email':
      case 'user-disabled':
        return AppFailure(FailureType.wrongCredentials, error.code);
      case 'email-already-in-use':
        return AppFailure(FailureType.emailInUse, error.code);
      case 'weak-password':
        return AppFailure(FailureType.weakPassword, error.code);
      case 'network-request-failed':
        return AppFailure(FailureType.noInternet, error.code);
    }
    return AppFailure(FailureType.unknown, error.code);
  }
  if (error is FirebaseException) {
    switch (error.code) {
      case 'unavailable':
      case 'deadline-exceeded':
      case 'network-request-failed':
        return AppFailure(FailureType.noInternet, error.code);
      case 'permission-denied':
        return AppFailure(FailureType.notAllowed, error.code);
    }
    return AppFailure(FailureType.unknown, error.code);
  }
  return AppFailure(FailureType.unknown, error.toString());
}

/// Runs [action] and rethrows any error as an [AppFailure].
Future<T> guard<T>(Future<T> Function() action) async {
  try {
    return await action();
  } catch (error) {
    throw toFailure(error);
  }
}

// -------------------------------------------------------------- helpers ----

DateTime _date(Object? value) =>
    value is Timestamp ? value.toDate() : DateTime.now();

double _double(Object? value) => value is num ? value.toDouble() : 0;

int? _intOrNull(Object? value) => value is num ? value.toInt() : null;

String _string(Object? value) => value is String ? value : '';

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  return fallback;
}

// ---------------------------------------------------------------- users ----

JsonMap userToMap(AppUser user) => {
  'name': user.name,
  'email': user.email,
  'role': user.role.name,
  'studentNumber': user.studentNumber,
  'createdAt': FieldValue.serverTimestamp(),
};

AppUser userFromDoc(Doc doc) {
  final data = doc.data() ?? const {};
  return AppUser(
    uid: doc.id,
    name: _string(data['name']),
    email: _string(data['email']),
    role: _enum(UserRole.values, data['role'], UserRole.student),
    studentNumber: data['studentNumber'] as String?,
  );
}

// -------------------------------------------------------------- classes ----

JsonMap classToMap(ClassRoom classRoom) => {
  'name': classRoom.name,
  'teacherId': classRoom.teacherId,
  'teacherName': classRoom.teacherName,
  'joinCode': classRoom.joinCode,
  'createdAt': Timestamp.fromDate(classRoom.createdAt),
};

ClassRoom classFromDoc(Doc doc) {
  final data = doc.data() ?? const {};
  return ClassRoom(
    id: doc.id,
    name: _string(data['name']),
    teacherId: _string(data['teacherId']),
    teacherName: _string(data['teacherName']),
    joinCode: _string(data['joinCode']),
    createdAt: _date(data['createdAt']),
  );
}

JsonMap enrollmentToMap(Enrollment enrollment) => {
  'classId': enrollment.classId,
  'teacherId': enrollment.teacherId,
  'studentId': enrollment.studentId,
  'studentName': enrollment.studentName,
  'studentNumber': enrollment.studentNumber,
  'joinedAt': FieldValue.serverTimestamp(),
};

Enrollment enrollmentFromDoc(Doc doc) {
  final data = doc.data() ?? const {};
  return Enrollment(
    classId: _string(data['classId']),
    teacherId: _string(data['teacherId']),
    studentId: _string(data['studentId']),
    studentName: _string(data['studentName']),
    studentNumber: _string(data['studentNumber']),
    joinedAt: _date(data['joinedAt']),
  );
}

// ----------------------------------------------------------------- quiz ----

/// The questions only. Enrolled students can read this document, so the
/// correct answers are never stored in it (see [quizKeyToMap]).
JsonMap quizToMap(Quiz quiz) => {
  'classId': quiz.classId,
  'teacherId': quiz.teacherId,
  'title': quiz.title,
  'questions': [
    for (final question in quiz.questions)
      {'text': question.text, 'options': question.options},
  ],
  'updatedAt': FieldValue.serverTimestamp(),
};

/// The answer key, in `quiz_keys/{classId}`: readable only by the teacher.
JsonMap quizKeyToMap(Quiz quiz) => {
  'classId': quiz.classId,
  'teacherId': quiz.teacherId,
  'answers': quiz.correctAnswers ?? const <int>[],
  'updatedAt': FieldValue.serverTimestamp(),
};

/// The answers stored in a `quiz_keys` document.
List<int> answerKeyFromDoc(Doc doc) {
  final raw = doc.data()?['answers'] as List<dynamic>? ?? const [];
  return [for (final value in raw) _intOrNull(value) ?? -1];
}

Quiz quizFromDoc(Doc doc) {
  final data = doc.data() ?? const {};
  final rawQuestions = data['questions'] as List<dynamic>? ?? const [];
  return Quiz(
    id: doc.id,
    classId: _string(data['classId']),
    teacherId: _string(data['teacherId']),
    title: _string(data['title']),
    questions: [
      for (final raw in rawQuestions)
        if (raw is Map)
          QuizQuestion(
            text: _string(raw['text']),
            options: [
              for (final option in raw['options'] as List<dynamic>? ?? const [])
                _string(option),
            ],
          ),
    ],
  );
}

// ------------------------------------------------------------- sessions ----

JsonMap sessionToMap(AttendanceSession session) => {
  'classId': session.classId,
  'className': session.className,
  'teacherId': session.teacherId,
  'mode': session.mode.name,
  'quizId': session.quizId,
  'location': GeoPoint(session.location.latitude, session.location.longitude),
  'accuracy': session.location.accuracy,
  'radius': session.radius,
  'startTime': Timestamp.fromDate(session.startTime),
  'expiryTime': Timestamp.fromDate(session.expiryTime),
  'closed': session.closed,
};

AttendanceSession sessionFromDoc(Doc doc) {
  final data = doc.data() ?? const {};
  final point = data['location'];
  return AttendanceSession(
    id: doc.id,
    classId: _string(data['classId']),
    className: _string(data['className']),
    teacherId: _string(data['teacherId']),
    mode: _enum(SessionMode.values, data['mode'], SessionMode.punchIn),
    quizId: data['quizId'] as String?,
    location: LocationFix(
      latitude: point is GeoPoint ? point.latitude : 0,
      longitude: point is GeoPoint ? point.longitude : 0,
      accuracy: _double(data['accuracy']),
    ),
    radius: _double(data['radius']),
    startTime: _date(data['startTime']),
    expiryTime: _date(data['expiryTime']),
    closed: data['closed'] == true,
    presentCount: _intOrNull(data['presentCount']),
    rejectedCount: _intOrNull(data['rejectedCount']),
    totalCount: _intOrNull(data['totalCount']),
  );
}

// -------------------------------------------------------------- records ----

/// [serverTime] true stores the server's clock in `time`, which is what the
/// Security Rules require for a student's own attempt.
JsonMap recordToMap(AttendanceRecord record, {required bool serverTime}) {
  final location = record.location;
  return {
    'sessionId': record.sessionId,
    'classId': record.classId,
    'teacherId': record.teacherId,
    'studentId': record.studentId,
    'studentName': record.studentName,
    'studentNumber': record.studentNumber,
    'time': serverTime
        ? FieldValue.serverTimestamp()
        : Timestamp.fromDate(record.time),
    'status': record.status.name,
    'mode': record.mode.name,
    'location': location == null
        ? null
        : GeoPoint(location.latitude, location.longitude),
    'distance': record.distance,
    'accuracy': record.accuracy,
    'isMocked': record.isMocked,
    'quizScore': record.quizScore,
    'answers': record.answers,
  };
}

AttendanceRecord recordFromDoc(Doc doc) {
  final data = doc.data() ?? const {};
  final point = data['location'];
  final accuracy = data['accuracy'];
  final distance = data['distance'];
  final answers = data['answers'];
  return AttendanceRecord(
    sessionId: _string(data['sessionId']),
    classId: _string(data['classId']),
    teacherId: _string(data['teacherId']),
    studentId: _string(data['studentId']),
    studentName: _string(data['studentName']),
    studentNumber: _string(data['studentNumber']),
    time: _date(data['time']),
    status: _enum(
      AttendanceStatus.values,
      data['status'],
      AttendanceStatus.absent,
    ),
    mode: _enum(SessionMode.values, data['mode'], SessionMode.punchIn),
    location: point is GeoPoint
        ? LocationFix(
            latitude: point.latitude,
            longitude: point.longitude,
            accuracy: _double(accuracy),
            isMocked: data['isMocked'] == true,
          )
        : null,
    distance: distance is num ? distance.toDouble() : null,
    accuracy: accuracy is num ? accuracy.toDouble() : null,
    isMocked: data['isMocked'] == true,
    quizScore: _intOrNull(data['quizScore']),
    answers: answers is List
        ? [for (final a in answers) a is num ? a.toInt() : -1]
        : null,
    overrideReason: data['overrideReason'] is String
        ? data['overrideReason'] as String
        : null,
    originalStatus: data['originalStatus'] == null
        ? null
        : _enum(
            AttendanceStatus.values,
            data['originalStatus'],
            AttendanceStatus.absent,
          ),
  );
}
