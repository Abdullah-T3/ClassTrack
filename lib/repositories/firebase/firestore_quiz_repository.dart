import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/models.dart';
import '../repositories.dart';
import 'firestore_mappers.dart';

/// Quizzes in Cloud Firestore (FR5). Each class has one quiz, stored at
/// `quizzes/{classId}`.
class FirestoreQuizRepository implements QuizRepository {
  FirestoreQuizRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<JsonMap> get _quizzes =>
      _db.collection(Collections.quizzes);

  @override
  Future<Quiz?> getQuizForClass(String classId) => getQuiz(classId);

  @override
  Future<Quiz?> getQuiz(String quizId) {
    return guard(() async {
      final doc = await _quizzes.doc(quizId).get();
      return doc.exists ? quizFromDoc(doc) : null;
    });
  }

  @override
  Future<void> saveQuiz(Quiz quiz) {
    return guard(
      () => _quizzes.doc(quiz.id).set(quizToMap(quiz)).timeout(writeTimeout),
    );
  }
}
