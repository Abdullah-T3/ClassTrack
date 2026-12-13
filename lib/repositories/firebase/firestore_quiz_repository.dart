import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/models.dart';
import '../repositories.dart';
import 'firestore_mappers.dart';

/// Quizzes in Cloud Firestore (FR5). Each class has one quiz, stored as two
/// documents with the class ID as their ID:
///
/// * `quizzes/{classId}`: title and questions, readable by enrolled students;
/// * `quiz_keys/{classId}`: the correct answers, readable only by the teacher.
///
/// Keeping the key apart means a student cannot read the answers from the
/// quiz document before or during the quiz.
class FirestoreQuizRepository implements QuizRepository {
  FirestoreQuizRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<JsonMap> get _quizzes =>
      _db.collection(Collections.quizzes);

  CollectionReference<JsonMap> get _keys =>
      _db.collection(Collections.quizKeys);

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
  Future<Quiz?> getQuizWithAnswers(String quizId) {
    return guard(() async {
      final quiz = await getQuiz(quizId);
      if (quiz == null) return null;
      final key = await _keys.doc(quizId).get();
      return key.exists ? quiz.withAnswerKey(answerKeyFromDoc(key)) : quiz;
    });
  }

  @override
  Future<void> saveQuiz(Quiz quiz) {
    // One batch: the questions and the key are saved together or not at all.
    final batch = _db.batch()
      ..set(_quizzes.doc(quiz.id), quizToMap(quiz))
      ..set(_keys.doc(quiz.id), quizKeyToMap(quiz));
    return guard(() => batch.commit().timeout(writeTimeout));
  }
}
