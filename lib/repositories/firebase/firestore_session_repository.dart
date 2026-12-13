import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/attendance_logic.dart';
import '../../models/models.dart';
import '../repositories.dart';
import 'firestore_mappers.dart';

/// Attendance sessions in Cloud Firestore (FR3).
class FirestoreSessionRepository implements SessionRepository {
  FirestoreSessionRepository(this._db);

  final FirebaseFirestore _db;

  /// Firestore allows at most 30 values in a `whereIn` filter.
  static const _whereInLimit = 30;

  CollectionReference<JsonMap> get _sessions =>
      _db.collection(Collections.sessions);

  @override
  Future<AttendanceSession> createSession({
    required ClassRoom classRoom,
    required SessionMode mode,
    required LocationFix location,
    required double radius,
    required DateTime startTime,
    String? quizId,
  }) {
    return guard(() async {
      final doc = _sessions.doc();
      final session = AttendanceSession(
        id: doc.id,
        classId: classRoom.id,
        className: classRoom.name,
        teacherId: classRoom.teacherId,
        mode: mode,
        quizId: quizId,
        location: location,
        radius: radius,
        startTime: startTime,
        // expiryTime = startTime + 2 minutes.
        expiryTime: expiryFor(startTime),
      );
      await doc.set(sessionToMap(session)).timeout(writeTimeout);
      return session;
    });
  }

  @override
  Stream<AttendanceSession?> watchSession(String sessionId) {
    return _sessions
        .doc(sessionId)
        .snapshots()
        .map((doc) => doc.exists ? sessionFromDoc(doc) : null)
        .handleError((Object error) => throw toFailure(error));
  }

  @override
  Stream<List<AttendanceSession>> watchSessionsForClasses(
    List<String> classIds,
  ) {
    if (classIds.isEmpty) return Stream.value(const []);
    final ids = classIds.take(_whereInLimit).toList();
    return _sessions
        .where('classId', whereIn: ids)
        .snapshots()
        .map((snapshot) {
          // Sorted here instead of in the query, so no composite index is needed.
          final list = snapshot.docs.map(sessionFromDoc).toList()
            ..sort((a, b) => b.startTime.compareTo(a.startTime));
          return list;
        })
        .handleError((Object error) => throw toFailure(error));
  }

  @override
  Future<void> endSession(String sessionId, DateTime now) {
    return guard(
      () => _sessions
          .doc(sessionId)
          .update({'expiryTime': Timestamp.fromDate(now)})
          .timeout(writeTimeout),
    );
  }

  @override
  Future<void> closeSession({
    required String sessionId,
    required int presentCount,
    required int rejectedCount,
    required int totalCount,
  }) {
    return guard(
      () => _sessions
          .doc(sessionId)
          .update({
            'closed': true,
            'presentCount': presentCount,
            'rejectedCount': rejectedCount,
            'totalCount': totalCount,
          })
          .timeout(writeTimeout),
    );
  }
}
