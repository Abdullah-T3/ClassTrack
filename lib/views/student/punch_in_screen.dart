import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../viewmodels/punch_in_view_model.dart';
import '../routes.dart';
import '../ui_text.dart';
import '../widgets/common.dart';
import '../widgets/countdown_ring.dart';
import '../widgets/distance_card.dart';
import '../widgets/formatters.dart';
import '../widgets/message_card.dart';
import '../widgets/punch_button.dart';

/// D5. Mode 1: the student PUNCH IN screen.
///
/// This widget contains no Firestore or location code (FR9). It reads
/// `PunchState` from [PunchInViewModel] and draws one of thirteen states:
/// locating, ready inside, ready outside, submitting, accepted, rejected,
/// expired, already recorded, mock location, permission needed, permission
/// blocked, location off and no internet (plus a generic error).
class PunchInScreen extends StatefulWidget {
  const PunchInScreen({super.key});

  @override
  State<PunchInScreen> createState() => _PunchInScreenState();
}

class _PunchInScreenState extends State<PunchInScreen>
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

  /// Coming back from system Settings: check the location again, because the
  /// student may have just allowed the permission or switched GPS on.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    final vm = context.read<PunchInViewModel>();
    if (vm.state == PunchState.permissionBlocked ||
        vm.state == PunchState.locationOff) {
      vm.refreshLocation();
    }
  }

  /// "Allow location": explain why first, then let the ViewModel run the
  /// permission flow (which shows the system dialog).
  Future<void> _allowLocation() async {
    final vm = context.read<PunchInViewModel>();
    final accepted = await AppRoutes.showLocationRationale(context);
    if (accepted) await vm.refreshLocation();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PunchInViewModel>();
    final session = vm.session;
    final state = vm.state;
    final expired = state == PunchState.expired;

    // The large ring. Greyed out once the session has expired.
    Widget ring = CountdownRing(
      expiryTime: session.expiryTime,
      total: session.duration,
      caption: UiText.remaining,
      onFinished: vm.onTimerFinished,
    );
    if (expired) {
      ring = Opacity(
        opacity: 0.55,
        child: ColorFiltered(
          // Saturation 0 turns every colour into grey.
          colorFilter: const ColorFilter.matrix(<double>[
            0.2126, 0.7152, 0.0722, 0, 0, //
            0.2126, 0.7152, 0.0722, 0, 0, //
            0.2126, 0.7152, 0.0722, 0, 0, //
            0, 0, 0, 1, 0,
          ]),
          child: ring,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          session.className,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          // The countdown stays visible even when the body is scrolled.
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.lg),
            child: Center(
              child: CountdownRing(
                expiryTime: session.expiryTime,
                total: session.duration,
                size: CountdownRingSize.pill,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            OfflineStrip(
              visible: state == PunchState.noInternet,
              message: AppStrings.noInternet,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.sm,
                  AppSpacing.screen,
                  AppSpacing.xxl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: ring),
                    const SizedBox(height: AppSpacing.xl),
                    _locationArea(vm),
                    const SizedBox(height: AppSpacing.xl),
                    PunchButton(
                      state: _buttonState(state),
                      label: UiText.punchIn,
                      submittingLabel: UiText.checking,
                      onPressed: vm.canPunch ? vm.punchIn : null,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    // Result message under the button, cross-faded.
                    MessageSwitcher(
                      messageKey: state,
                      child: _resultMessage(vm),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Maps the ViewModel state to the look of the button.
  PunchButtonState _buttonState(PunchState state) => switch (state) {
    PunchState.readyInside || PunchState.readyOutside => PunchButtonState.idle,
    PunchState.submitting => PunchButtonState.submitting,
    PunchState.accepted => PunchButtonState.accepted,
    PunchState.rejectedOutside => PunchButtonState.rejected,
    _ => PunchButtonState.disabled,
  };

  /// The distance card, or the card that replaces it when the location
  /// cannot be read.
  Widget _locationArea(PunchInViewModel vm) {
    switch (vm.state) {
      case PunchState.permissionNeeded:
        return MessageCard(
          kind: MessageKind.warning,
          icon: Icons.location_disabled,
          title: AppStrings.permissionNeeded,
          actionLabel: UiText.allowLocation,
          onAction: _allowLocation,
        );
      case PunchState.permissionBlocked:
        return MessageCard(
          kind: MessageKind.error,
          icon: Icons.location_disabled,
          title: AppStrings.permissionBlocked,
          actionLabel: UiText.openSettings,
          onAction: vm.openSettings,
        );
      case PunchState.locationOff:
        return MessageCard(
          kind: MessageKind.warning,
          icon: Icons.location_off,
          title: AppStrings.locationOff,
          actionLabel: UiText.turnOn,
          onAction: vm.openSettings,
        );
      // Already recorded: no location is read, so there is nothing to show
      // here; the message under the button gives the saved result.
      case PunchState.alreadyRecorded:
        return const SizedBox.shrink();
      default:
        break;
    }

    final distance = vm.distance;
    final fix = vm.fix;
    final hasFix = distance != null;
    final loading = vm.state == PunchState.locating;
    final inside = hasFix ? vm.isInside : null;

    return DistanceCard(
      loading: loading,
      loadingLabel: UiText.gettingLocation,
      inside: inside,
      distance: distance,
      radius: vm.radius,
      headline: hasFix
          ? UiText.youAreFrom(formatDistance(distance))
          : UiText.locationUnknown,
      detail: hasFix
          ? UiText.radiusAndAccuracy(
              UiText.meters(vm.radius),
              formatAccuracy(fix?.accuracy),
            )
          : null,
      statusLabel: !hasFix
          ? null
          : (inside!
                ? UiText.insideArea
                : UiText.outsideAreaAt(formatDistance(distance))),
    );
  }

  /// The message under the button for the current state, or null.
  Widget? _resultMessage(PunchInViewModel vm) {
    final record = vm.record;
    final distance = formatDistance(vm.distance ?? record?.distance);

    switch (vm.state) {
      case PunchState.locating:
      case PunchState.readyInside:
      case PunchState.submitting:
      case PunchState.permissionNeeded:
      case PunchState.permissionBlocked:
      case PunchState.locationOff:
        return null;

      case PunchState.readyOutside:
        // The button stays enabled, with a warning.
        return Text(
          UiText.outsideWarning,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: context.statusColors.danger,
            fontWeight: FontWeight.w600,
          ),
        );

      case PunchState.accepted:
        return MessageCard(
          kind: MessageKind.success,
          title: AppStrings.attendanceRecorded,
          message: record == null
              ? null
              : UiText.recordedAt(formatTime(record.time), distance),
        );

      case PunchState.rejectedOutside:
        return MessageCard(
          kind: MessageKind.error,
          title: AppStrings.outsideAllowedArea,
          message: UiText.awayLimit(distance, UiText.meters(vm.radius)),
        );

      case PunchState.expired:
        return const MessageCard(
          kind: MessageKind.error,
          icon: Icons.timer_off_outlined,
          title: AppStrings.sessionExpired,
          message: UiText.sessionExpiredHint,
        );

      case PunchState.alreadyRecorded:
        return MessageCard(
          kind: MessageKind.info,
          title: AppStrings.alreadyRecorded,
          // The earlier result and its time, for example "Present · 10:02".
          message: record == null
              ? null
              : UiText.earlierResult(
                  UiText.statusLabel(record.status),
                  formatTime(record.time),
                ),
        );

      case PunchState.mockLocation:
        return MessageCard(
          kind: MessageKind.error,
          icon: Icons.gps_off,
          title: AppStrings.mockLocation,
          message: AppStrings.mockLocationHint,
          actionLabel: AppStrings.tryAgain,
          onAction: vm.refreshLocation,
        );

      case PunchState.noInternet:
        return MessageCard(
          kind: MessageKind.warning,
          icon: Icons.wifi_off,
          title: AppStrings.noInternet,
          message: UiText.noInternetHint,
          actionLabel: AppStrings.tryAgain,
          onAction: vm.refreshLocation,
        );

      case PunchState.error:
        return MessageCard(
          kind: MessageKind.error,
          title: vm.errorMessage ?? AppStrings.somethingWentWrong,
          actionLabel: AppStrings.tryAgain,
          onAction: vm.refreshLocation,
        );
    }
  }
}
