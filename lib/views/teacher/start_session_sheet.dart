import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/failures.dart';
import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../viewmodels/session_view_model.dart';
import '../ui_text.dart';
import '../widgets/common.dart';
import '../widgets/formatters.dart';
import '../widgets/message_card.dart';
import '../widgets/radius_diagram.dart';

/// C5. "Start attendance session" sheet: mode, radius, the teacher's
/// location and the fixed 2-minute duration.
///
/// Pops with the created [AttendanceSession].
class StartSessionSheet extends StatefulWidget {
  const StartSessionSheet({super.key});

  @override
  State<StartSessionSheet> createState() => _StartSessionSheetState();
}

class _StartSessionSheetState extends State<StartSessionSheet>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// When the teacher comes back from system Settings (after allowing the
  /// permission or switching GPS on), try to read the location again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    final vm = context.read<SessionViewModel>();
    if (vm.locationStatus == LocationStatus.failed) vm.fetchLocation();
  }

  Future<void> _start() async {
    final navigator = Navigator.of(context);
    final session = await context.read<SessionViewModel>().startSession();
    if (session != null && mounted) navigator.pop(session);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SessionViewModel>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final error = vm.errorMessage;

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                0,
                AppSpacing.screen,
                AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    UiText.startAttendanceSession,
                    style: theme.textTheme.headlineSmall,
                  ),
                  Text(
                    vm.classRoom.name,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  _ModeSection(vm: vm),
                  const SizedBox(height: AppSpacing.xl),

                  _RadiusSection(vm: vm),
                  const SizedBox(height: AppSpacing.xl),

                  // ---- Location ----
                  Text(UiText.yourLocation, style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.sm),
                  _LocationRow(vm: vm),
                  const SizedBox(height: AppSpacing.lg),

                  // ---- Duration (fixed) ----
                  const _DurationRow(),
                  if (error != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    MessageCard(kind: MessageKind.error, title: error),
                  ],
                ],
              ),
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
              key: const Key('confirmStartSessionButton'),
              label: UiText.startSession,
              icon: Icons.play_arrow_rounded,
              loading: vm.isLoading,
              // Disabled until the location has been found.
              onPressed: vm.canStart ? _start : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// The "Your location" row: loading, found (with accuracy) or a problem card
/// with the action that fixes it.
class _LocationRow extends StatelessWidget {
  const _LocationRow({required this.vm});

  final SessionViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;

    Widget box({required Widget leading, required Widget text, Color? color}) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: color ?? scheme.surface,
          borderRadius: AppRadius.cardBorder,
          border: Border.all(color: status.outline),
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: AppSpacing.md),
            Expanded(child: text),
          ],
        ),
      );
    }

    switch (vm.locationStatus) {
      case LocationStatus.idle:
      case LocationStatus.loading:
        return box(
          leading: const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          text: Text(UiText.gettingLocation, style: theme.textTheme.bodyLarge),
        );

      case LocationStatus.found:
        final fix = vm.location;
        final weak = fix?.isWeak ?? false;
        final accuracy = formatAccuracy(fix?.accuracy);
        return box(
          color: weak ? status.warningContainer : null,
          leading: Icon(
            weak ? Icons.warning_amber_rounded : Icons.check_circle,
            color: weak ? status.warning : status.success,
          ),
          text: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                UiText.locationFound(accuracy),
                key: const Key('locationFoundText'),
                style: theme.textTheme.bodyLarge,
              ),
              if (weak)
                Text(
                  AppStrings.weakGps,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: status.warning,
                  ),
                ),
            ],
          ),
        );

      case LocationStatus.failed:
        final failure = vm.locationFailure;
        final type = failure?.type ?? FailureType.unknown;
        final (String label, VoidCallback action) = switch (type) {
          FailureType.permissionDenied => (
            UiText.allowLocation,
            vm.fetchLocation,
          ),
          FailureType.permissionDeniedForever => (
            UiText.openSettings,
            vm.openSettings,
          ),
          FailureType.locationOff => (UiText.turnOn, vm.openSettings),
          _ => (AppStrings.tryAgain, vm.fetchLocation),
        };
        return MessageCard(
          kind: type == FailureType.noInternet
              ? MessageKind.warning
              : MessageKind.error,
          icon: type == FailureType.noInternet
              ? Icons.wifi_off
              : Icons.location_off,
          title: failure?.message ?? AppStrings.somethingWentWrong,
          actionLabel: label,
          onAction: action,
        );
    }
  }
}

/// "Mode": Punch-In or Quiz. Quiz is disabled until the class has a quiz.
class _ModeSection extends StatelessWidget {
  const _ModeSection({required this.vm});

  final SessionViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(UiText.mode, style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        ChoiceCard(
          key: const Key('modePunchIn'),
          selected: vm.mode == SessionMode.punchIn,
          icon: Icons.location_on_outlined,
          title: UiText.modePunchIn,
          subtitle: UiText.punchInDescription,
          onTap: () => vm.setMode(SessionMode.punchIn),
        ),
        const SizedBox(height: AppSpacing.sm),
        ChoiceCard(
          key: const Key('modeQuiz'),
          selected: vm.mode == SessionMode.quiz,
          enabled: vm.hasQuiz,
          icon: Icons.quiz_outlined,
          title: UiText.modeQuiz,
          // Disabled with a hint when the class has no quiz yet.
          subtitle: vm.hasQuiz ? UiText.quizDescription : AppStrings.noQuizYet,
          onTap: () => vm.setMode(SessionMode.quiz),
        ),
      ],
    );
  }
}

/// "Allowed radius": the value, the slider, three shortcut chips and a small
/// diagram. The limits and the value itself belong to [SessionViewModel].
class _RadiusSection extends StatelessWidget {
  const _RadiusSection({required this.vm});

  final SessionViewModel vm;

  /// Shortcut chips under the slider.
  static const _presets = [15.0, 25.0, 50.0];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                UiText.allowedRadius,
                style: theme.textTheme.titleSmall,
              ),
            ),
            Text(
              UiText.meters(vm.radius),
              key: const Key('radiusValue'),
              style: theme.textTheme.displaySmall?.copyWith(
                color: scheme.primary,
              ),
            ),
          ],
        ),
        Slider(
          key: const Key('radiusSlider'),
          value: vm.radius,
          min: SessionViewModel.minRadius,
          max: SessionViewModel.maxRadius,
          divisions:
              ((SessionViewModel.maxRadius - SessionViewModel.minRadius) / 5)
                  .round(),
          label: UiText.meters(vm.radius),
          semanticFormatterCallback: (value) => UiText.meters(value),
          onChanged: vm.setRadius,
        ),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final preset in _presets)
              ChoiceChip(
                label: Text(UiText.meters(preset)),
                selected: vm.radius == preset,
                onSelected: (_) => vm.setRadius(preset),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        RadiusDiagram(radius: vm.radius, maxRadius: SessionViewModel.maxRadius),
      ],
    );
  }
}

/// The duration is fixed by the assignment, so this row is read-only.
class _DurationRow extends StatelessWidget {
  const _DurationRow();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: context.statusColors.neutralContainer,
        borderRadius: AppRadius.cardBorder,
      ),
      child: Row(
        children: [
          Icon(Icons.timer_outlined, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(UiText.duration, style: theme.textTheme.bodyLarge),
          ),
          // Flexible: with large text the value wraps
          // instead of overflowing the row.
          Flexible(
            flex: 2,
            child: Text(
              UiText.twoMinutes,
              textAlign: TextAlign.end,
              style: theme.textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}
