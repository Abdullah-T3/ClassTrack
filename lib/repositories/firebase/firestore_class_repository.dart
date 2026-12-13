import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/attendance_logic.dart';
import '../../core/failures.dart';
import '../../models/models.dart';
import '../repositories.dart';
import 'firestore_mappers.dart';

/// Classes and enrolments in Cloud Firestore (FR2).
class FirestoreClassRepository implements ClassRepository {
  FirestoreClassRepository(this._db, {Random? random})
    : _random = random ?? Random.secure();

  final FirebaseFirestore _db;
  final Random _random;

  /// Letters and digits that are hard to confuse (no O/0, I/1).
  static const _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  CollectionReference<JsonMap> get _classes =>
      _db.collection(Collections.classes);
  CollectionReference<JsonMap> get _enrollments =>
      _db.collection(Collections.enrollments);

  String _newJoinCode() => String.fromCharCodes(
    Iterable.generate(
      6,
      (_) => _codeAlphabet.codeUnitAt(_random.nextInt(_codeAlphabet.length)),
    ),
  );

  @override
  Future<ClassRoom> createClass({
    required String name,
    required AppUser teacher,
  }) {
    return guard(() async {
      // Make sure no other class already uses the code.
      var joinCode = _newJoinCode();
      for (var attempt = 0; attempt < 5; attempt++) {
        if (await findByJoinCode(joinCode) == null) break;
        joinCode = _newJoinCode();
      }
      final doc = _classes.doc();
      final classRoom = ClassRoom(
        id: doc.id,
        name: name,
        teacherId: teacher.uid,
        teacherName: teacher.name,
        joinCode: joinCode,
        createdAt: DateTime.now(),
      );
      await doc.set(classToMap(classRoom)).timeout(writeTimeout);
      return classRoom;
    });
  }

  @override
  Stream<List<ClassRoom>> watchTeacherClasses(String teacherId) {
    return _classes
        .where('teacherId', isEqualTo: teacherId)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs.map(classFromDoc).toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return list;
        })
        .handleError((Object error) => throw toFailure(error));
  }

  @override
  Stream<List<ClassRoom>> watchStudentClasses(String studentId) {
    return _enrollments
        .where('studentId', isEqualTo: studentId)
        .snapshots()
        .asyncMap((snapshot) async {
          // Each enrolment points at a class; load those classes.
          final docs = await Future.wait([
            for (final enrollment in snapshot.docs)
              _classes.doc(enrollment.data()['classId'] as String).get(),
          ]);
          final list = docs.where((d) => d.exists).map(classFromDoc).toList()
            ..sort((a, b) => a.name.compareTo(b.name));
          return list;
        })
        .handleError((Object error) => throw toFailure(error));
  }

  @override
  Future<ClassRoom?> findByJoinCode(String joinCode) {
    return guard(() async {
      final snapshot = await _classes
          .where('joinCode', isEqualTo: joinCode)
          .limit(1)
          .get();
      return snapshot.docs.isEmpty ? null : classFromDoc(snapshot.docs.first);
    });
  }

  @override
  Future<ClassRoom> joinClass({
    required String joinCode,
    required AppUser student,
  }) {
    return guard(() async {
      final classRoom = await findByJoinCode(joinCode);
      if (classRoom == null) {
        throw const AppFailure(FailureType.classNotFound);
      }
      // The fixed ID "{classId}_{uid}" allows one enrolment per student.
      final doc = _enrollments.doc(enrollmentIdFor(classRoom.id, student.uid));
      if ((await doc.get()).exists) {
        throw const AppFailure(FailureType.alreadyEnrolled);
      }
      await doc
          .set(
            enrollmentToMap(
              Enrollment(
                classId: classRoom.id,
                teacherId: classRoom.teacherId,
                studentId: student.uid,
                studentName: student.name,
                studentNumber: student.studentNumber ?? '',
                joinedAt: DateTime.now(),
              ),
            ),
          )
          .timeout(writeTimeout);
      return classRoom;
    });
  }

  @override
  Stream<List<Enrollment>> watchEnrollments({
    required String classId,
    required String teacherId,
  }) {
    // Both filters are needed: the Security Rules only let a teacher list
    // enrolments whose teacherId is their own uid.
    return _enrollments
        .where('classId', isEqualTo: classId)
        .where('teacherId', isEqualTo: teacherId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(enrollmentFromDoc).toList())
        .handleError((Object error) => throw toFailure(error));
  }

  @override
  Stream<List<Enrollment>> watchTeacherEnrollments(String teacherId) {
    return _enrollments
        .where('teacherId', isEqualTo: teacherId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(enrollmentFromDoc).toList())
        .handleError((Object error) => throw toFailure(error));
  }
}
