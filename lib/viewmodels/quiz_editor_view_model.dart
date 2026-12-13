import '../core/attendance_logic.dart';
import '../core/strings.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';
import 'base_view_model.dart';

/// One question while the teacher is still typing it.
class EditableQuestion {
  EditableQuestion({this.text = '', List<String>? options, this.correctIndex})
    : options = options ?? List.filled(4, '');

  String text;

  /// Four options, A to D.
  List<String> options;

  /// Null until the teacher marks the correct answer.
  int? correctIndex;

  /// Complete = has text, four non-empty options and a correct answer.
  bool get isComplete =>
      text.trim().isNotEmpty &&
      options.length == 4 &&
      options.every((o) => o.trim().isNotEmpty) &&
      correctIndex != null;
}

/// Quiz editor: the teacher creates the five multiple-choice questions that
/// are stored in Firestore (FR5).
class QuizEditorViewModel extends BaseViewModel {
  QuizEditorViewModel(this._quizzes, {required this.classRoom}) {
    load();
  }

  final QuizRepository _quizzes;
  final ClassRoom classRoom;

  String _title = '';
  List<EditableQuestion> _questions = List.generate(
    quizQuestionCount,
    (_) => EditableQuestion(),
  );
  bool _hasUnsavedChanges = false;
  bool _hasLoaded = false;

  String get title => _title;
  List<EditableQuestion> get questions => _questions;
  bool get hasLoaded => _hasLoaded;

  /// True when the teacher has edited something since the last save.
  bool get hasUnsavedChanges => _hasUnsavedChanges;

  int get completeCount => _questions.where((q) => q.isComplete).length;

  /// Saving is allowed only when the title and all five questions are done.
  bool get canSave =>
      !isLoading &&
      _title.trim().isNotEmpty &&
      completeCount == quizQuestionCount;

  /// Loads the existing quiz of this class, if there is one.
  Future<void> load() async {
    setLoading(true);
    try {
      final quiz = await _quizzes.getQuizWithAnswers(classRoom.id);
      if (quiz != null) {
        _title = quiz.title;
        _questions = [
          for (final q in quiz.questions)
            EditableQuestion(
              text: q.text,
              options: [...q.options],
              correctIndex: q.correctIndex,
            ),
        ];
        // Guard against a stored quiz with fewer than five questions.
        while (_questions.length < quizQuestionCount) {
          _questions.add(EditableQuestion());
        }
      }
    } catch (error) {
      setError(messageFor(error));
    } finally {
      _hasLoaded = true;
      setLoading(false);
    }
  }

  void setTitle(String value) {
    _title = value;
    _markChanged();
  }

  void setQuestionText(int question, String value) {
    _questions[question].text = value;
    _markChanged();
  }

  void setOption(int question, int option, String value) {
    _questions[question].options[option] = value;
    _markChanged();
  }

  void setCorrect(int question, int option) {
    _questions[question].correctIndex = option;
    _markChanged();
  }

  void _markChanged() {
    _hasUnsavedChanges = true;
    notifyListeners();
  }

  /// Saves the quiz. Returns true on success.
  Future<bool> save() async {
    if (!canSave) {
      setError(AppStrings.completeQuizToSave);
      return false;
    }
    setError(null);
    setLoading(true);
    try {
      await _quizzes.saveQuiz(
        Quiz(
          // One quiz per class: the class ID is the quiz ID.
          id: classRoom.id,
          classId: classRoom.id,
          teacherId: classRoom.teacherId,
          title: _title.trim(),
          questions: [
            for (final q in _questions)
              QuizQuestion(
                text: q.text.trim(),
                options: q.options.map((o) => o.trim()).toList(),
                correctIndex: q.correctIndex!,
              ),
          ],
        ),
      );
      _hasUnsavedChanges = false;
      return true;
    } catch (error) {
      setError(messageFor(error));
      return false;
    } finally {
      setLoading(false);
    }
  }
}
