import 'dart:math' as math;

/// Pure attendance rules.
///
/// This file imports nothing from Flutter, Firebase or Geolocator, so every
/// function here can be unit-tested on a laptop without a device or emulator.
/// The same checks are repeated in `firestore.rules`, because a phone can be
/// tampered with (FR7).

/// How long an attendance session stays open (FR3).
const Duration sessionDuration = Duration(minutes: 2);

/// Number of questions in a Mode 2 quiz (FR5).
const int quizQuestionCount = 5;

/// A fix worse than this many metres is shown as "weak GPS".
const double weakAccuracyMeters = 30;

/// The app's clock. Tests pass a fixed clock instead of [DateTime.now].
typedef Clock = DateTime Function();

/// A student is inside the area when the distance is less than or equal to
/// the radius. The boundary (distance == radius) counts as inside.
bool isWithinRadius(double distance, double radius) => distance <= radius;

/// A session is active strictly before its expiry time. At the expiry instant
/// it is already closed.
bool isSessionActive(DateTime now, DateTime expiryTime) =>
    now.isBefore(expiryTime);

/// expiryTime = startTime + 2 minutes (FR3).
DateTime expiryFor(DateTime startTime) => startTime.add(sessionDuration);

/// Time left before [expiryTime], never negative.
Duration remainingTime(DateTime now, DateTime expiryTime) {
  final left = expiryTime.difference(now);
  return left.isNegative ? Duration.zero : left;
}

/// True when every one of the [count] questions has an answer.
bool allAnswered(List<int?> answers, [int count = quizQuestionCount]) =>
    answers.length == count && answers.every((a) => a != null);

/// Number of answers that match the answer key (score out of 5, FR5).
int calculateScore(List<int?> answers, List<int> correctAnswers) {
  var score = 0;
  for (var i = 0; i < correctAnswers.length; i++) {
    if (i < answers.length && answers[i] == correctAnswers[i]) score++;
  }
  return score;
}

/// The outcome of one attendance attempt.
enum AttemptResult {
  accepted,
  outsideArea,
  sessionExpired,
  alreadyRecorded,
  mockLocation,
}

/// Decides what happens to an attempt. The order matters:
/// 1. one record per student, 2. the session must still be active,
/// 3. the location must be real, 4. the student must be inside the radius.
AttemptResult evaluateAttempt({
  required DateTime now,
  required DateTime expiryTime,
  required double distance,
  required double radius,
  required bool hasRecord,
  bool isMocked = false,
}) {
  if (hasRecord) return AttemptResult.alreadyRecorded;
  if (!isSessionActive(now, expiryTime)) return AttemptResult.sessionExpired;
  if (isMocked) return AttemptResult.mockLocation;
  if (!isWithinRadius(distance, radius)) return AttemptResult.outsideArea;
  return AttemptResult.accepted;
}

/// Great-circle distance in metres between two GPS points (haversine formula).
double distanceInMeters(double lat1, double lon1, double lat2, double lon2) {
  const earthRadius = 6371000.0; // metres
  final dLat = _toRadians(lat2 - lat1);
  final dLon = _toRadians(lon2 - lon1);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_toRadians(lat1)) *
          math.cos(_toRadians(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadius * c;
}

double _toRadians(double degrees) => degrees * math.pi / 180;

/// The document ID of a student's single record for a session. A fixed ID is
/// what lets the backend enforce "one record per student".
String recordIdFor(String sessionId, String studentId) =>
    '${sessionId}_$studentId';

/// The document ID of a student's enrolment in a class.
String enrollmentIdFor(String classId, String studentId) =>
    '${classId}_$studentId';
