import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/attendance_logic.dart';
import '../../core/failures.dart';
import '../../models/models.dart';
import '../repositories.dart';
import 'firestore_mappers.dart';

/// Attendance records in Cloud Firestore (FR6, FR8).
///
/// A record's ID is always `{sessionId}_{studentUid}`, so a student can have
/// only one per session. `firestore.rules` enforces the same thing on the
/// backend (FR7).
class FirestoreAttendanceRepository implements AttendanceRepository {
  FirestoreAttendanceRepository(this._db);

  final FirebaseFirestore _db;

  static const _absentBatchSize = 10;

  CollectionReference<JsonMap> get _records =>
      _db.collection(Collections.records);

  @override
  Future<AttendanceRecord?> getRecord({
    required String sessionId,
    required String studentId,
  }) {
    return guard(() async {
      final doc = await _records.doc(recordIdFor(sessionId, studentId)).get();
      return doc.exists ? recordFromDoc(doc) : null;
    });
  }

  @override
  Future<void> submitRecord(AttendanceRecord record) {
    return guard(() async {
      final doc = _records.doc(record.id);
      var alreadyExists = false;
      // A transaction always talks to the server. That gives two guarantees:
      // it fails when the phone is offline (nothing is queued for later), and
      // the "no record yet" check and the write happen as one step.
      await _db
          .runTransaction((transaction) async {
            final existing = await transaction.get(doc);
            if (existing.exists) {
              alreadyExists = true;
              return;
            }
            transaction.set(doc, recordToMap(record, serverTime: true));
          })
          .timeout(writeTimeout);
      if (alreadyExists) {
        throw const AppFailure(FailureType.alreadyRecorded);
      }
    });
  }

  @override
  Stream<List<AttendanceRecord>> watchSessionRecords({
    required String sessionId,
    required String teacherId,
  }) {
    // snapshots() is a live stream: the teacher's list updates on each
    // punch-in without refreshing. Both filters are needed because the
    // Security Rules only let a teacher list records of their own sessions.
    return _records
        .where('sessionId', isEqualTo: sessionId)
        .where('teacherId', isEqualTo: teacherId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(recordFromDoc).toList())
        .handleError((Object error) => throw toFailure(error));
  }

  @override
  Stream<List<AttendanceRecord>> watchStudentRecords(String studentId) {
    return _records
        .where('studentId', isEqualTo: studentId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(recordFromDoc).toList())
        .handleError((Object error) => throw toFailure(error));
  }

  @override
  Future<void> markAbsent({
    required AttendanceSession session,
    required List<Enrollment> absentees,
    required DateTime time,
  }) {
    return guard(() async {
      // The Security Rules read one enrolment document per absent record, and
      // a batched write may read at most 20 documents in its rules. Writing
      // in groups of 10 stays safely under that limit.
      for (var start = 0; start < absentees.length; start += _absentBatchSize) {
        final batch = _db.batch();
        for (final student in absentees.skip(start).take(_absentBatchSize)) {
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
          batch.set(
            _records.doc(record.id),
            recordToMap(record, serverTime: false),
          );
        }
        await batch.commit().timeout(writeTimeout);
      }
    });
  }

  @override
  Future<void> saveQuizScores(Map<String, int> scoresByRecordId) {
    return guard(() async {
      final entries = scoresByRecordId.entries.toList();
      // Each update makes the rules read the session and the answer key;
      // small batches keep every write well under the read limit.
      for (var start = 0; start < entries.length; start += _scoreBatchSize) {
        final batch = _db.batch();
        for (final entry in entries.skip(start).take(_scoreBatchSize)) {
          batch.update(_records.doc(entry.key), {'quizScore': entry.value});
        }
        await batch.commit().timeout(writeTimeout);
      }
    });
  }

  static const _scoreBatchSize = 5;

  @override
  Future<void> overrideStatus({
    required AttendanceRecord record,
    required AttendanceStatus status,
    required String reason,
  }) {
    return guard(
      () => _records
          .doc(record.id)
          .update({
            'status': status.name,
            'overrideReason': reason,
            'overriddenAt': FieldValue.serverTimestamp(),
            // Kept from the first change, so it always shows what the
            // system recorded.
            'originalStatus': (record.originalStatus ?? record.status).name,
          })
          .timeout(writeTimeout),
    );
  }
}
