import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../viewmodels/join_class_view_model.dart';
import '../routes.dart';
import '../ui_text.dart';
import '../widgets/code_input.dart';
import '../widgets/common.dart';
import '../widgets/message_card.dart';

/// D2. Join a class by typing the six-character code, or open the QR
/// scanner.
class JoinClassScreen extends StatelessWidget {
  const JoinClassScreen({super.key});

  Future<void> _join(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final joined = await context.read<JoinClassViewModel>().joinByCode();
    if (joined == null) return; // the error is shown on the screen
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(AppStrings.classJoined)));
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<JoinClassViewModel>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final error = vm.errorMessage;
    final offline = error == AppStrings.noInternet;

    return Scaffold(
      appBar: AppBar(title: const Text(UiText.joinAClass)),
      bottomNavigationBar: SafeArea(
        minimum: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.sm,
          AppSpacing.screen,
          // Keeps the button above the keyboard.
          MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
        ),
        child: PrimaryButton(
          key: const Key('joinButton'),
          label: UiText.join,
          loading: vm.isLoading,
          // Disabled until six characters are entered.
          onPressed: vm.canJoin ? () => _join(context) : null,
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            OfflineStrip(visible: offline, message: AppStrings.noInternet),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.md,
                  AppSpacing.screen,
                  AppSpacing.xxl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      UiText.enterCodeHint,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    CodeInput(
                      length: JoinClassViewModel.codeLength,
                      initialValue: vm.code,
                      enabled: !vm.isLoading,
                      hasError: error != null && !offline,
                      semanticLabel: UiText.joinCode,
                      onChanged: vm.setCode,
                      onSubmitted: vm.canJoin ? () => _join(context) : null,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    // "No class found with this code", "You are already in
                    // this class" and other failures.
                    MessageSwitcher(
                      messageKey: error,
                      child: error == null || offline
                          ? null
                          : MessageCard(kind: MessageKind.error, title: error),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const _OrDivider(),
                    const SizedBox(height: AppSpacing.xl),
                    SecondaryButton(
                      key: const Key('scanQrButton'),
                      label: UiText.scanQrCode,
                      icon: Icons.qr_code_scanner,
                      onPressed: vm.isLoading
                          ? null
                          : () => AppRoutes.openScanQr(context, vm),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const _PrivacyCaption(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A line, the word "or", a line.
class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            UiText.or,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// Small print under the scan button: the photo never leaves the phone.
class _PrivacyCaption extends StatelessWidget {
  const _PrivacyCaption();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.lock_outline, size: 14, color: scheme.onSurfaceVariant),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            UiText.scanPrivacy,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
