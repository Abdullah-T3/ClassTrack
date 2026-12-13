import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/attendance_logic.dart';
import '../../core/failures.dart';
import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../services/server_clock.dart';
import '../../viewmodels/quiz_view_model.dart';
import '../routes.dart';
import '../shared/system_screens.dart';
import '../ui_text.dart';
import '../widgets/common.dart';
import '../widgets/countdown_ring.dart';
import '../widgets/distance_card.dart';
import '../widgets/formatters.dart';
import '../widgets/message_card.dart';
import 'quiz_result_screen.dart';

/// D6. Mode 2: the location-restricted quiz.
///
/// A sticky header keeps the countdown and the progress visible. Questions
/// are shown one per page. "Submit quiz" stays disabled until all five are
/// answered (the rule itself is `canSubmit` in [QuizViewModel]).
class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

/// How urgent the header looks: normal, amber under 30 s, red under 10 s.
enum _Urgency { normal, warning, danger }

class _QuizScreenState extends State<QuizScreen> with WidgetsBindingObserver {
  Timer? _urgencyTimer;
  _Urgency _urgency = _Urgency.normal;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Checks once a second whether the header colour has to change. setState
    // is only called when it really changes (twice per session).
    _urgencyTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _updateUrgency(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateUrgency());
  }

  void _updateUrgency() {
    if (!mounted) return;
    final session = context.read<QuizViewModel>().session;
    final now = (context.read<ServerClock?>()?.now ?? DateTime.now)();
    final seconds = session.remaining(now).inSeconds;
    final next = seconds <= CountdownThresholds.dangerSeconds
        ? _Urgency.danger
        : (seconds <= CountdownThresholds.warningSeconds
              ? _Urgency.warning
              : _Urgency.normal);
    if (next != _urgency) setState(() => _urgency = next);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    final vm = context.read<QuizViewModel>();
    // Back from system Settings: try the location again.
    if (vm.locationStatus == QuizLocationStatus.problem) vm.refreshLocation();
  }

  @override
  void dispose() {
    _urgencyTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _submit() async {
    final vm = context.read<QuizViewModel>();
    final confirmed = await showConfirmDialog(
      context,
      title: UiText.submitTitle,
      message: UiText.submitMessage,
      confirmLabel: UiText.submit,
      cancelLabel: UiText.cancel,
    );
    if (confirmed) await vm.submit();
  }

  Future<void> _fixLocation(QuizViewModel vm) async {
    final type = vm.locationFailure?.type;
    if (type == FailureType.permissionDenied) {
      final accepted = await AppRoutes.showLocationRationale(context);
      if (accepted) await vm.refreshLocation();
    } else if (type == FailureType.permissionDeniedForever ||
        type == FailureType.locationOff) {
      await vm.openSettings();
    } else {
      await vm.refreshLocation();
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<QuizViewModel>();
    final session = vm.session;

    final Widget body;
    switch (vm.status) {
      case QuizStatus.loading:
        body = const _Centered(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: AppSpacing.lg),
              Text(UiText.loadingQuiz),
            ],
          ),
        );
      case QuizStatus.failed:
        body = ErrorView(detail: vm.errorMessage);
      case QuizStatus.submitted:
      case QuizStatus.rejectedOutside:
        body = const QuizResultView();
      case QuizStatus.alreadyRecorded:
        // With the saved record the result can be reviewed; without it
        // (it could not be read) only the message is shown.
        body = vm.record != null
            ? const QuizResultView()
            : _Centered(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.screen),
                  child: MessageCard(
                    kind: MessageKind.info,
                    title: vm.statusMessage ?? AppStrings.alreadyRecorded,
                  ),
                ),
              );
      case QuizStatus.expired:
        body = _Expired(onBack: () => Navigator.of(context).pop());
      case QuizStatus.inProgress:
      case QuizStatus.submitting:
        body = _InProgress(
          vm: vm,
          urgency: _urgency,
          onSubmit: _submit,
          onFixLocation: () => _fixLocation(vm),
        );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          session.className,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(child: body),
    );
  }
}

class _Centered extends StatelessWidget {
  const _Centered({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(child: child);
}

/// The timer ended before the quiz was submitted: questions are locked.
class _Expired extends StatelessWidget {
  const _Expired({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.screen),
      child: Column(
        children: [
          const MessageCard(
            kind: MessageKind.error,
            icon: Icons.timer_off_outlined,
            title: AppStrings.sessionExpired,
            message: UiText.sessionExpiredHint,
          ),
          const Spacer(),
          PrimaryButton(label: UiText.backToClass, onPressed: onBack),
        ],
      ),
    );
  }
}

class _InProgress extends StatelessWidget {
  const _InProgress({
    required this.vm,
    required this.urgency,
    required this.onSubmit,
    required this.onFixLocation,
  });

  final QuizViewModel vm;
  final _Urgency urgency;
  final VoidCallback onSubmit;
  final VoidCallback onFixLocation;

  @override
  Widget build(BuildContext context) {
    final submitting = vm.status == QuizStatus.submitting;
    final error = vm.errorMessage;
    final offline = error == AppStrings.noInternet;
    return Column(
      children: [
        OfflineStrip(visible: offline, message: AppStrings.noInternet),

        // ---- Sticky header: it is outside the scroll view ----
        _QuizHeader(vm: vm, urgency: urgency),

        // ---- The current question ----
        Expanded(
          child: _QuestionPage(
            vm: vm,
            enabled: !submitting,
            error: offline ? null : error,
            onFixLocation: onFixLocation,
          ),
        ),

        // ---- Back / Next, or Submit on the last question ----
        _QuizNavBar(vm: vm, submitting: submitting, onSubmit: onSubmit),
      ],
    );
  }
}

/// Five small dots: filled when answered, ringed for the current question.
/// Tapping a dot jumps to that question. On the last page the unanswered
/// ones turn amber so the student can see what is missing.
class _QuestionDots extends StatelessWidget {
  const _QuestionDots({required this.vm});

  final QuizViewModel vm;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = context.statusColors;
    final highlightMissing = vm.isLastQuestion && !vm.allQuestionsAnswered;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < quizQuestionCount; i++)
          // Flexible: on a very narrow header the five dots share the width.
          Flexible(
            child: Semantics(
              button: true,
              label: UiText.goToQuestion(i + 1),
              selected: vm.currentIndex == i,
              child: InkResponse(
                key: Key('questionDot-$i'),
                onTap: () => vm.goTo(i),
                radius: 22,
                // A 36 dp wide, 48 dp tall touch area around a 14 dp dot.
                child: SizedBox(
                  width: 36,
                  height: AppSizes.touchTarget,
                  child: Center(
                    child: AnimatedContainer(
                      duration: AppDurations.fast,
                      width: vm.currentIndex == i ? 18 : 14,
                      height: vm.currentIndex == i ? 18 : 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: vm.answers[i] != null
                            ? scheme.primary
                            : (highlightMissing
                                  ? status.warningFill
                                  : Colors.transparent),
                        border: Border.all(
                          color: vm.answers[i] != null
                              ? scheme.primary
                              : (highlightMissing
                                    ? status.warningFill
                                    : scheme.outline),
                          width: vm.currentIndex == i ? 3 : 2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// One answer option: letter badge, text and a radio mark.
class _OptionCard extends StatelessWidget {
  const _OptionCard({
    super.key,
    required this.letter,
    required this.text,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String letter;
  final String text;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer : scheme.surface,
          borderRadius: AppRadius.cardBorder,
          border: Border.all(
            color: selected ? scheme.primary : status.outline,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: enabled ? onTap : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? scheme.primary
                            : status.neutralContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        letter,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? scheme.onPrimary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        text,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: selected
                              ? scheme.onPrimaryContainer
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The slim location row under the header: locating, inside / outside the
/// area, or the problem with the button that fixes it.
class _QuizLocationRow extends StatelessWidget {
  const _QuizLocationRow({required this.vm, required this.onFixLocation});

  final QuizViewModel vm;
  final VoidCallback onFixLocation;

  @override
  Widget build(BuildContext context) {
    switch (vm.locationStatus) {
      case QuizLocationStatus.locating:
        return const DistanceCard(
          compact: true,
          loading: true,
          loadingLabel: UiText.gettingLocation,
        );
      case QuizLocationStatus.ready:
        if (vm.isMockLocation) {
          return MessageCard(
            kind: MessageKind.error,
            icon: Icons.gps_off,
            title: AppStrings.mockLocation,
            message: AppStrings.mockLocationHint,
            actionLabel: AppStrings.tryAgain,
            onAction: vm.refreshLocation,
          );
        }
        final distance = formatDistance(vm.distance);
        return DistanceCard(
          compact: true,
          loading: false,
          loadingLabel: UiText.gettingLocation,
          inside: vm.isInside,
          statusLabel: vm.isInside
              ? UiText.insideAreaAt(distance)
              : UiText.outsideAreaAt(distance),
        );
      case QuizLocationStatus.problem:
        final type = vm.locationFailure?.type;
        final String action = switch (type) {
          FailureType.permissionDenied => UiText.allowLocation,
          FailureType.permissionDeniedForever => UiText.openSettings,
          FailureType.locationOff => UiText.turnOn,
          _ => AppStrings.tryAgain,
        };
        return MessageCard(
          kind: MessageKind.warning,
          icon: Icons.location_disabled,
          title: vm.locationFailure?.message ?? AppStrings.locationTimeout,
          actionLabel: action,
          onAction: onFixLocation,
        );
    }
  }
}

/// The sticky header: countdown, quiz title, progress text and the dots.
/// Its background turns amber and then red as the time runs out.
class _QuizHeader extends StatelessWidget {
  const _QuizHeader({required this.vm, required this.urgency});

  final QuizViewModel vm;
  final _Urgency urgency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;
    final Color headerColor = switch (urgency) {
      _Urgency.normal => scheme.surface,
      _Urgency.warning => status.warningContainer,
      _Urgency.danger => status.dangerContainer,
    };
    return AnimatedContainer(
      duration: AppDurations.fast,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: headerColor,
        border: Border(bottom: BorderSide(color: status.outline)),
      ),
      child: Row(
        children: [
          CountdownRing(
            expiryTime: vm.session.expiryTime,
            total: vm.session.duration,
            size: CountdownRingSize.medium,
            onFinished: vm.onTimerFinished,
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (vm.quiz != null)
                  Text(
                    vm.quiz!.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                Text(
                  UiText.answeredOf(vm.answeredCount, quizQuestionCount),
                  key: const Key('quizProgress'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.75),
                  ),
                ),
                const SizedBox(height: 4),
                _QuestionDots(vm: vm),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One question with its four options, under the location row.
class _QuestionPage extends StatelessWidget {
  const _QuestionPage({
    required this.vm,
    required this.enabled,
    required this.error,
    required this.onFixLocation,
  });

  final QuizViewModel vm;

  /// False while the quiz is being submitted.
  final bool enabled;

  /// A failure to show under the options, or null.
  final String? error;
  final VoidCallback onFixLocation;

  static const _letters = ['A', 'B', 'C', 'D'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final question = vm.currentQuestion;
    final index = vm.currentIndex;
    final error = this.error;
    return ListView(
      // A new key per question gives a new scroll position, so every
      // question starts at the top.
      key: ValueKey('question-page-$index'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        AppSpacing.lg,
      ),
      children: [
        _QuizLocationRow(vm: vm, onFixLocation: onFixLocation),
        const SizedBox(height: AppSpacing.lg),
        if (question != null) ...[
          Text(
            UiText.questionOf(index + 1, quizQuestionCount),
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(question.text, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.lg),
          for (var o = 0; o < question.options.length; o++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _OptionCard(
                key: Key('option-$o'),
                letter: o < _letters.length ? _letters[o] : '${o + 1}',
                text: question.options[o],
                selected: vm.answers[index] == o,
                enabled: enabled,
                onTap: () => vm.selectAnswer(index, o),
              ),
            ),
        ],
        if (error != null) MessageCard(kind: MessageKind.error, title: error),
      ],
    );
  }
}

/// Back and Next; on the last question Next becomes "Submit quiz", with the
/// reason shown above it while it is disabled.
class _QuizNavBar extends StatelessWidget {
  const _QuizNavBar({
    required this.vm,
    required this.submitting,
    required this.onSubmit,
  });

  final QuizViewModel vm;
  final bool submitting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = context.statusColors;
    final hint = vm.submitHint;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.sm,
        AppSpacing.screen,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (vm.isLastQuestion && hint != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                hint,
                key: const Key('submitHint'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: status.warning,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('quizBackButton'),
                  onPressed: vm.isFirstQuestion || submitting ? null : vm.back,
                  child: const Text(UiText.back),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 2,
                child: vm.isLastQuestion
                    ? PrimaryButton(
                        key: const Key('submitQuizButton'),
                        label: UiText.submitQuiz,
                        loading: submitting,
                        // Null (disabled) until all five are answered
                        // and a real position is known.
                        onPressed: vm.canSubmit ? onSubmit : null,
                      )
                    : PrimaryButton(
                        key: const Key('quizNextButton'),
                        label: UiText.next,
                        onPressed: vm.next,
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
