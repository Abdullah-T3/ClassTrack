/// Ready-made objects shared by the tests.
library;

import 'package:classtrack/core/attendance_logic.dart';
import 'package:classtrack/models/models.dart';

const testTeacher = AppUser(
  uid: 'teacher1',
  name: 'Dr Test Teacher',
  email: 'teacher@example.com',
  role: UserRole.teacher,
);

const testStudent = AppUser(
  uid: 'student1',
  name: 'Test Student',
  email: 'student@example.com',
  role: UserRole.student,
  studentNumber: '20260001',
);

final testClass = ClassRoom(
  id: 'class1',
  name: 'Mobile Programming II',
  teacherId: testTeacher.uid,
  teacherName: testTeacher.name,
  joinCode: 'ABC234',
  createdAt: DateTime(2026, 12, 1),
);

/// The teacher's position when the session started.
const teacherFix = LocationFix(latitude: 30, longitude: 31, accuracy: 5);

/// Metres covered by one degree of latitude with the app's haversine formula.
const double _metersPerDegree = 111194.92664455873;

/// A position exactly [meters] north of the teacher.
LocationFix fixAt(double meters, {bool isMocked = false}) => LocationFix(
  latitude: teacherFix.latitude + meters / _metersPerDegree,
  longitude: teacherFix.longitude,
  accuracy: 5,
  isMocked: isMocked,
);

/// The fixed "now" used by tests that pass a clock.
final testNow = DateTime(2026, 12, 14, 10, 0, 30);

/// A session that started 30 seconds before [testNow] (90 seconds left).
AttendanceSession testSession({
  SessionMode mode = SessionMode.punchIn,
  double radius = 25,
  DateTime? startTime,
}) {
  final start = startTime ?? testNow.subtract(const Duration(seconds: 30));
  return AttendanceSession(
    id: 'session1',
    classId: testClass.id,
    className: testClass.name,
    teacherId: testTeacher.uid,
    mode: mode,
    quizId: mode == SessionMode.quiz ? testClass.id : null,
    location: teacherFix,
    radius: radius,
    startTime: start,
    expiryTime: expiryFor(start),
  );
}

/// Five questions whose correct answers are options 0, 1, 2, 3 and 0.
final testQuiz = Quiz(
  id: testClass.id,
  classId: testClass.id,
  teacherId: testTeacher.uid,
  title: 'Lecture 4 quiz',
  questions: [
    for (var i = 0; i < quizQuestionCount; i++)
      QuizQuestion(
        text: 'Question ${i + 1}?',
        options: [
          'Option A${i + 1}',
          'Option B${i + 1}',
          'Option C${i + 1}',
          'Option D${i + 1}',
        ],
        correctIndex: i % 4,
      ),
  ],
);

Enrollment testEnrollment({
  String studentId = 'student1',
  String name = 'Test Student',
  String number = '20260001',
}) {
  return Enrollment(
    classId: testClass.id,
    teacherId: testTeacher.uid,
    studentId: studentId,
    studentName: name,
    studentNumber: number,
    joinedAt: DateTime(2026, 12, 2),
  );
}

AttendanceRecord testRecord({
  String studentId = 'student1',
  String name = 'Test Student',
  AttendanceStatus status = AttendanceStatus.present,
  double distance = 12,
  int? quizScore,
  List<int>? answers,
  DateTime? time,
}) {
  return AttendanceRecord(
    sessionId: 'session1',
    classId: testClass.id,
    teacherId: testTeacher.uid,
    studentId: studentId,
    studentName: name,
    studentNumber: '2026000${studentId.hashCode % 10}',
    time: time ?? testNow,
    status: status,
    location: fixAt(distance),
    distance: distance,
    accuracy: 5,
    quizScore: quizScore,
    answers: answers,
  );
}
