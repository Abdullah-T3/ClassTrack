import 'package:classtrack/core/attendance_logic.dart';
import 'package:flutter_test/flutter_test.dart';

/// Unit tests for the pure attendance rules. They import no Flutter widgets,
/// no Firebase and no Geolocator, so they run without a device or emulator.
void main() {
  group('isWithinRadius (radius check)', () {
    test('U1: a distance below the radius is inside', () {
      expect(isWithinRadius(12, 25), isTrue);
    });

    test('U2: a distance equal to the radius (boundary) is inside', () {
      expect(isWithinRadius(25, 25), isTrue);
    });

    test('U3: a distance above the radius is outside', () {
      expect(isWithinRadius(25.01, 25), isFalse);
      expect(isWithinRadius(64, 25), isFalse);
    });
  });

  group('isSessionActive (session expiry)', () {
    final start = DateTime(2026, 12, 14, 10);
    final expiry = expiryFor(start);

    test('expiryTime is startTime + 2 minutes', () {
      expect(expiry, DateTime(2026, 12, 14, 10, 2));
      expect(expiry.difference(start), sessionDuration);
    });

    test('U4: one second before expiry the session is active', () {
      final now = expiry.subtract(const Duration(seconds: 1));
      expect(isSessionActive(now, expiry), isTrue);
    });

    test('U5: at the expiry instant and after it the session is closed', () {
      expect(isSessionActive(expiry, expiry), isFalse);
      expect(
        isSessionActive(expiry.add(const Duration(seconds: 1)), expiry),
        isFalse,
      );
    });

    test('remainingTime never goes below zero', () {
      expect(
        remainingTime(start.add(const Duration(seconds: 30)), expiry),
        const Duration(seconds: 90),
      );
      expect(
        remainingTime(expiry.add(const Duration(minutes: 5)), expiry),
        Duration.zero,
      );
    });
  });

  group('calculateScore (quiz score)', () {
    const key = [0, 1, 2, 3, 0];

    test('U6: all five answers correct gives 5', () {
      expect(calculateScore([0, 1, 2, 3, 0], key), 5);
    });

    test('U7: two correct gives 2, none correct gives 0', () {
      expect(calculateScore([0, 1, 0, 0, 1], key), 2);
      expect(calculateScore([3, 3, 3, 0, 3], key), 0);
    });

    test('an unanswered question scores nothing', () {
      expect(calculateScore([0, null, 2, null, 0], key), 3);
    });

    test('allAnswered needs every one of the five answers', () {
      expect(allAnswered([0, 1, 2, 3, null]), isFalse);
      expect(allAnswered([0, 1, 2, 3]), isFalse);
      expect(allAnswered([0, 1, 2, 3, 0]), isTrue);
    });
  });

  group('evaluateAttempt (one record per student and rule order)', () {
    final expiry = DateTime(2026, 12, 14, 10, 2);
    final duringSession = DateTime(2026, 12, 14, 10, 1);
    final afterSession = DateTime(2026, 12, 14, 10, 3);

    AttemptResult attempt({
      DateTime? now,
      double distance = 10,
      bool hasRecord = false,
      bool isMocked = false,
    }) {
      return evaluateAttempt(
        now: now ?? duringSession,
        expiryTime: expiry,
        distance: distance,
        radius: 25,
        hasRecord: hasRecord,
        isMocked: isMocked,
      );
    }

    test('inside the radius during the session is accepted', () {
      expect(attempt(), AttemptResult.accepted);
    });

    test('U8: a student who already has a record is refused', () {
      expect(attempt(hasRecord: true), AttemptResult.alreadyRecorded);
    });

    test('an existing record wins over every other check', () {
      expect(
        attempt(hasRecord: true, now: afterSession, distance: 500),
        AttemptResult.alreadyRecorded,
      );
    });

    test('an attempt after the expiry time is refused', () {
      expect(attempt(now: afterSession), AttemptResult.sessionExpired);
    });

    test('outside the radius is refused', () {
      expect(attempt(distance: 64), AttemptResult.outsideArea);
    });

    test('a mock (fake GPS) location is refused even when inside', () {
      expect(attempt(isMocked: true), AttemptResult.mockLocation);
    });
  });

  group('distanceInMeters (haversine)', () {
    test('the same point is 0 m away', () {
      expect(distanceInMeters(30, 31, 30, 31), 0);
    });

    test('one degree of latitude is about 111.2 km', () {
      expect(distanceInMeters(30, 31, 31, 31), closeTo(111195, 5));
    });

    test('a point 25 m north is 25 m away', () {
      const metersPerDegree = 111194.92664455873;
      final distance = distanceInMeters(30, 31, 30 + 25 / metersPerDegree, 31);
      expect(distance, closeTo(25, 0.001));
    });
  });

  test('record and enrolment IDs are built from both IDs', () {
    expect(recordIdFor('s1', 'u1'), 's1_u1');
    expect(enrollmentIdFor('c1', 'u1'), 'c1_u1');
  });
}
