import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/attendance_logic.dart';
import '../../models/models.dart';
import '../repositories.dart';
import 'firestore_mappers.dart';

/// Attendance sessions in Cloud Firestore (FR3).
class FirestoreSessionRepository implements SessionRepository {
  FirestoreSessionRepository(this._db);

  final FirebaseFirestore _db;

  /// Upper bound on live class queries for one screen.
  static const _classLimit = 30;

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
    final ids = classIds.toSet().take(_classLimit).toList();
    if (ids.isEmpty) return Stream.value(const []);
    // One query per class. The Security Rules let a user read a session only
    // if they teach or are enrolled in its class, and Firestore can check
    // that rule for a query only when the query names a single class.
    return _mergeLatest([
          for (final id in ids)
            _sessions
                .where('classId', isEqualTo: id)
                .snapshots()
                .map((snapshot) => snapshot.docs.map(sessionFromDoc).toList()),
        ])
        .map((lists) {
          // Sorted here instead of in the query, so no composite index is needed.
          return [for (final list in lists) ...list]
            ..sort((a, b) => b.startTime.compareTo(a.startTime));
        })
        .handleError((Object error) => throw toFailure(error));
  }

  /// Combines several streams into one that emits the latest value of each,
  /// once every stream has emitted at least once.
  static Stream<List<T>> _mergeLatest<T>(List<Stream<T>> streams) {
    late final StreamController<List<T>> controller;
    final latest = List<T?>.filled(streams.length, null);
    final seen = List<bool>.filled(streams.length, false);
    final subs = <StreamSubscription<T>>[];
    controller = StreamController<List<T>>(
      onListen: () {
        for (var i = 0; i < streams.length; i++) {
          subs.add(
            streams[i].listen((value) {
              latest[i] = value;
              seen[i] = true;
              if (seen.every((s) => s)) {
                controller.add([for (final v in latest) v as T]);
              }
            }, onError: controller.addError),
          );
        }
      },
      onPause: () {
        for (final sub in subs) {
          sub.pause();
        }
      },
      onResume: () {
        for (final sub in subs) {
          sub.resume();
        }
      },
      onCancel: () => Future.wait([for (final s in subs) s.cancel()]),
    );
    return controller.stream;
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
