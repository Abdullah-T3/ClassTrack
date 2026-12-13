import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/attendance_logic.dart';
import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../viewmodels/quiz_editor_view_model.dart';
import '../ui_text.dart';
import '../widgets/common.dart';
import '../widgets/message_card.dart';

/// C4. The teacher writes five multiple-choice questions, each with four
/// options and one correct answer. Save is disabled until all five are
/// complete.
class QuizEditorScreen extends StatelessWidget {
  const QuizEditorScreen({super.key});

  static const _letters = ['A', 'B', 'C', 'D'];

  Future<void> _save(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await context.read<QuizEditorViewModel>().save();
    if (!ok) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(AppStrings.quizSaved)));
    navigator.pop(true);
  }

  /// Asks before throwing away unsaved edits.
  Future<void> _confirmLeave(BuildContext context) async {
    final navigator = Navigator.of(context);
    final discard = await showConfirmDialog(
      context,
      title: UiText.discardTitle,
      message: UiText.discardMessage,
      confirmLabel: UiText.discard,
      cancelLabel: UiText.keepEditing,
      danger: true,
    );
    if (discard) navigator.pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<QuizEditorViewModel>();
    final theme = Theme.of(context);
    final error = vm.errorMessage;

    // PopScope blocks the back gesture while there are unsaved changes and
    // lets us show the "Discard changes?" dialog instead.
    return PopScope(
      canPop: !vm.hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(UiText.quizEditor),
              Text(
                UiText.completeOf(vm.completeCount, quizQuestionCount),
                key: const Key('quizProgressLabel'),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                key: const Key('saveQuizButton'),
                onPressed: vm.canSave ? () => _save(context) : null,
                child: vm.isLoading && vm.hasLoaded
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text(UiText.save),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: !vm.hasLoaded
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    AppSpacing.sm,
                    AppSpacing.screen,
                    AppSpacing.xxxl,
                  ),
                  children: [
                    if (error != null) ...[
                      MessageCard(kind: MessageKind.error, title: error),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                    // initialValue (not a controller) is enough here: the
                    // field is created after the quiz has loaded and every
                    // change is sent straight to the ViewModel.
                    TextFormField(
                      key: const Key('quizTitleField'),
                      initialValue: vm.title,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: UiText.quizTitle,
                        hintText: UiText.quizTitleHint,
                      ),
                      onChanged: vm.setTitle,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    for (var q = 0; q < vm.questions.length; q++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                        child: _QuestionCard(index: q, letters: _letters),
                      ),
                    if (!vm.canSave)
                      Text(
                        AppStrings.completeQuizToSave,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.index, required this.letters});

  final int index;
  final List<String> letters;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<QuizEditorViewModel>();
    final question = vm.questions[index];
    final theme = Theme.of(context);
    final status = context.statusColors;
    final done = question.isComplete;

    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    UiText.questionNumber(index + 1),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                // Complete = green check, otherwise an amber label.
                Icon(
                  done ? Icons.check_circle : Icons.pending_outlined,
                  size: 18,
                  color: done ? status.success : status.warning,
                ),
                const SizedBox(width: 4),
                Text(
                  done ? UiText.complete : UiText.incomplete,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: done ? status.success : status.warning,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              key: Key('question-$index-text'),
              initialValue: question.text,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: UiText.questionText),
              onChanged: (value) => vm.setQuestionText(index, value),
            ),
            const SizedBox(height: AppSpacing.md),
            for (var o = 0; o < question.options.length; o++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _OptionRow(
                  questionIndex: index,
                  optionIndex: o,
                  letter: letters[o],
                  text: question.options[o],
                  isCorrect: question.correctIndex == o,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One answer option: a radio button that marks it as correct, and its text.
class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.questionIndex,
    required this.optionIndex,
    required this.letter,
    required this.text,
    required this.isCorrect,
  });

  final int questionIndex;
  final int optionIndex;
  final String letter;
  final String text;
  final bool isCorrect;

  @override
  Widget build(BuildContext context) {
    final vm = context.read<QuizEditorViewModel>();
    final scheme = Theme.of(context).colorScheme;
    final status = context.statusColors;

    return Row(
      children: [
        Semantics(
          label: '${UiText.optionLabel(letter)}. ${UiText.markCorrect}',
          inMutuallyExclusiveGroup: true,
          checked: isCorrect,
          button: true,
          excludeSemantics: true,
          child: InkResponse(
            key: Key('question-$questionIndex-correct-$optionIndex'),
            onTap: () => vm.setCorrect(questionIndex, optionIndex),
            radius: 24,
            child: SizedBox.square(
              dimension: AppSizes.touchTarget,
              child: Icon(
                isCorrect
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: isCorrect ? status.success : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        Expanded(
          child: TextFormField(
            key: Key('question-$questionIndex-option-$optionIndex'),
            initialValue: text,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: UiText.optionLabel(letter),
              // The correct option is tinted green.
              fillColor: isCorrect ? status.successContainer : null,
              suffixIcon: isCorrect
                  ? Icon(Icons.check, color: status.success)
                  : null,
            ),
            onChanged: (value) =>
                vm.setOption(questionIndex, optionIndex, value),
          ),
        ),
      ],
    );
  }
}
