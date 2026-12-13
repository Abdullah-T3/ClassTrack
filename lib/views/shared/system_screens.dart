import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../ui_text.dart';
import '../widgets/common.dart';

/// Part E. Explains why a permission is needed before the system dialog is
/// shown. Returns true from `Navigator.pop` when the user taps Continue.
class PermissionRationaleScreen extends StatelessWidget {
  const PermissionRationaleScreen({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  /// Location: "ClassTrack uses your location only while you punch in…".
  const PermissionRationaleScreen.location({super.key})
    : icon = Icons.location_on_outlined,
      title = UiText.locationRationaleTitle,
      message = UiText.locationRationale;

  /// Camera: "The camera is used only to scan the class QR code."
  const PermissionRationaleScreen.camera({super.key})
    : icon = Icons.photo_camera_outlined,
      title = UiText.cameraRationaleTitle,
      message = UiText.cameraRationale;

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            0,
            AppSpacing.screen,
            AppSpacing.xl,
          ),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Simple illustration: the icon inside two rings,
                        // like a pin with its allowed radius.
                        Container(
                          width: 184,
                          height: 184,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: scheme.primaryContainer.withValues(
                              alpha: 0.5,
                            ),
                          ),
                          child: Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: scheme.primaryContainer,
                            ),
                            child: Icon(icon, size: 56, color: scheme.primary),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxxl),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          message,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              PrimaryButton(
                key: const Key('rationaleContinue'),
                label: UiText.continueLabel,
                onPressed: () => Navigator.of(context).pop(true),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text(UiText.notNow),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Part E. Generic error: icon, "Something went wrong", one line of detail
/// and "Try again". Used as a full screen or inside a screen body.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, this.detail, this.onRetry});

  /// One line of detail. Falls back to nothing.
  final String? detail;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isOffline = detail == AppStrings.noInternet;
    final showDetail =
        detail != null && detail != AppStrings.somethingWentWrong;
    return EmptyState(
      danger: !isOffline,
      title: isOffline ? AppStrings.noInternet : AppStrings.somethingWentWrong,
      message: isOffline
          ? UiText.noInternetHint
          : (showDetail ? detail! : AppStrings.tryAgain),
      actionLabel: onRetry == null ? null : AppStrings.tryAgain,
      onAction: onRetry,
    );
  }
}

/// [ErrorView] with its own scaffold, for routes that cannot be built at all.
class ErrorScreen extends StatelessWidget {
  const ErrorScreen({super.key, this.detail, this.onRetry});

  final String? detail;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ErrorView(detail: detail, onRetry: onRetry),
      ),
    );
  }
}
