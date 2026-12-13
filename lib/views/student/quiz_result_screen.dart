import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/attendance_logic.dart';
import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../viewmodels/quiz_view_model.dart';
import '../ui_text.dart';
import '../widgets/attendance_widgets.dart';
import '../widgets/common.dart';
import '../widgets/formatters.dart';
import '../widgets/message_card.dart';
import '../widgets/score_ring.dart';

/// D7. The quiz result: the score counting up from zero, the attendance
/// status, and a review of the five questions.
///
/// It is the body of the quiz route once the quiz is final, so it reads the
/// same [QuizViewModel] (the saved record, the questions and the answers).
class QuizResultView extends StatelessWidget {
  const QuizResultView({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<QuizViewModel>();
    final record = vm.record;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;

    final score = vm.score;
    final rejected =
        vm.status == QuizStatus.rejectedOutside ||
        (record?.isRejected ?? false);
    final answers = vm.answers;
    final questions = vm.questions;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.md,
              AppSpacing.screen,
              AppSpacing.lg,
            ),
            children: [
              _ResultBanner(vm: vm, rejected: rejected),
              const SizedBox(height: AppSpacing.lg),

              // ---- Score ----
              // The phone has no answer key, so the score is known only once
              // the teacher's app has marked the answers after the session.
              if (score != null)
                Center(
                  child: ScoreRing(
                    key: const Key('quizScoreRing'),
                    fraction: score / quizQuestionCount,
                    color: rejected ? status.neutral : scheme.primary,
                    // The number counts up together with the ring.
                    labelBuilder: (t) =>
                        '${(t * quizQuestionCount).round()} / $quizQuestionCount',
                  ),
                )
              else
                Text(
                  UiText.scorePending,
                  key: const Key('scorePendingText'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              if (record != null)
                Center(
                  child: AttendanceChip(status: record.status, dense: false),
                ),
              const SizedBox(height: AppSpacing.lg),

              // ---- Time and distance ----
              if (record != null) _SubmissionFacts(record: record),
              const SizedBox(height: AppSpacing.xl),

              // ---- Review ----
              if (questions.isNotEmpty) ...[
                Text(UiText.review, style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.md),
                for (var i = 0; i < questions.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: _ReviewCard(
                      number: i + 1,
                      question: questions[i],
                      answer: i < answers.length ? answers[i] : null,
                    ),
                  ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.sm,
            AppSpacing.screen,
            AppSpacing.lg,
          ),
          child: PrimaryButton(
            key: const Key('backToClassButton'),
            label: UiText.backToClass,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }
}

/// One reviewed question: the student's answer with a green check or a red
/// cross, and the correct answer when they were wrong.
class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.number,
    required this.question,
    required this.answer,
  });

  final int number;
  final QuizQuestion question;

  /// The option the student chose, or null when not answered.
  final int? answer;

  static String _letter(int index) =>
      index >= 0 && index < 4 ? 'ABCD'[index] : '${index + 1}';

  String _optionText(int index) {
    final text = index >= 0 && index < question.options.length
        ? question.options[index]
        : '';
    return '${_letter(index)}. $text';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;
    final answer = this.answer;
    // Students never receive the answer key, so normally this is null and
    // the card shows only the chosen answer.
    final key = question.correctIndex;
    final correct = key != null && answer != null && answer == key;

    Widget line(IconData icon, Color color, String label, String text) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(color: color),
              ),
              Text(text, style: theme.textTheme.bodyLarge),
            ],
          ),
        ),
      ],
    );

    return Card(
      child: Padding(
        padding: AppSpacing.cardPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              UiText.questionNumber(number),
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(question.text, style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.md),
            line(
              key == null
                  ? Icons.radio_button_checked
                  : correct
                  ? Icons.check_circle
                  : Icons.cancel,
              key == null
                  ? scheme.onSurfaceVariant
                  : correct
                  ? status.success
                  : status.danger,
              UiText.yourAnswer,
              answer == null ? UiText.notAnswered : _optionText(answer),
            ),
            if (key != null && !correct) ...[
              const SizedBox(height: AppSpacing.sm),
              line(
                Icons.check_circle_outline,
                status.success,
                UiText.correctAnswer,
                _optionText(key),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// When the quiz was submitted and how far from the teacher.
class _SubmissionFacts extends StatelessWidget {
  const _SubmissionFacts({required this.record});

  final AttendanceRecord record;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: InfoRow(
                icon: Icons.schedule,
                label: UiText.submissionTime,
                value: formatTimeWithSeconds(record.time),
              ),
            ),
            Expanded(
              child: InfoRow(
                icon: Icons.social_distance,
                label: UiText.distanceLabel,
                value: formatDistance(record.distance),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The message at the top of the result: recorded, rejected for location
/// (red, shown before the score) or already recorded.
class _ResultBanner extends StatelessWidget {
  const _ResultBanner({required this.vm, required this.rejected});

  final QuizViewModel vm;
  final bool rejected;

  @override
  Widget build(BuildContext context) {
    final record = vm.record;
    if (rejected) {
      return MessageCard(
        kind: MessageKind.error,
        title: AppStrings.outsideAllowedArea,
        message: record?.distance == null
            ? null
            : UiText.awayLimit(
                formatDistance(record!.distance),
                UiText.meters(vm.radius),
              ),
      );
    }
    if (vm.status == QuizStatus.alreadyRecorded) {
      return const MessageCard(
        kind: MessageKind.info,
        title: AppStrings.alreadyRecorded,
      );
    }
    return const MessageCard(
      kind: MessageKind.success,
      title: AppStrings.attendanceRecorded,
    );
  }
}
