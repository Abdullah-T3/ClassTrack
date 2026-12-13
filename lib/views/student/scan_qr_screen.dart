import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../viewmodels/join_class_view_model.dart';
import '../routes.dart';
import '../ui_text.dart';
import '../widgets/common.dart';
import '../widgets/message_card.dart';

/// D3. The AI feature: scan the class join QR code.
///
/// The screen has four states that follow `ScanStatus` in
/// [JoinClassViewModel]: capture, processing, result and failure. Taking the
/// photo and running the on-device ML Kit model happen in the ViewModel and
/// its repositories; this widget only shows the input image and the result.
class ScanQrScreen extends StatefulWidget {
  const ScanQrScreen({super.key});

  @override
  State<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends State<ScanQrScreen> {
  /// The camera explanation is shown once, before the first photo.
  // TODO(main-session): the repositories cannot tell whether the camera
  // permission was already granted, so the rationale is shown once per visit
  // to this screen instead of only before the first system dialog.
  bool _cameraExplained = false;

  Future<void> _takePhoto() async {
    final vm = context.read<JoinClassViewModel>();
    if (!_cameraExplained) {
      final accepted = await AppRoutes.showCameraRationale(context);
      if (!accepted) return;
      _cameraExplained = true;
    }
    await vm.scan(fromCamera: true);
  }

  Future<void> _join() async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final joined = await context.read<JoinClassViewModel>().joinScanned();
    if (joined == null) return; // the error is shown on the screen
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text(AppStrings.classJoined)));
    // Close the scanner and the "Join a class" screen behind it.
    navigator.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<JoinClassViewModel>();

    final Widget body = switch (vm.scanStatus) {
      ScanStatus.idle => _Capture(
        key: const ValueKey('capture'),
        onTakePhoto: _takePhoto,
        onChoose: () => vm.scan(fromCamera: false),
      ),
      ScanStatus.processing => _Processing(
        key: const ValueKey('processing'),
        imagePath: vm.imagePath,
      ),
      ScanStatus.found => _Result(
        key: const ValueKey('result'),
        vm: vm,
        onJoin: _join,
      ),
      ScanStatus.failed => _Failure(key: const ValueKey('failure'), vm: vm),
    };

    return Scaffold(
      appBar: AppBar(title: const Text(UiText.scanQrCode)),
      body: SafeArea(
        child: AnimatedSwitcher(duration: AppDurations.fast, child: body),
      ),
    );
  }
}

// ------------------------------------------------------------- capture ----

class _Capture extends StatelessWidget {
  const _Capture({
    super.key,
    required this.onTakePhoto,
    required this.onChoose,
  });

  final VoidCallback onTakePhoto;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.sm,
        AppSpacing.screen,
        AppSpacing.lg,
      ),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Illustration: a QR code inside a phone-shaped frame.
                    Container(
                      width: 168,
                      height: 208,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: scheme.primary, width: 3),
                      ),
                      child: Icon(
                        Icons.qr_code_2,
                        size: 112,
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    Text(
                      UiText.scanInstruction,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      UiText.scanPrivacy,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          PrimaryButton(
            key: const Key('takePhotoButton'),
            label: UiText.takePhoto,
            icon: Icons.photo_camera_outlined,
            onPressed: onTakePhoto,
          ),
          const SizedBox(height: AppSpacing.md),
          SecondaryButton(
            key: const Key('chooseFromGalleryButton'),
            label: UiText.chooseFromGallery,
            icon: Icons.photo_library_outlined,
            onPressed: onChoose,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------- processing ----

class _Processing extends StatelessWidget {
  const _Processing({super.key, required this.imagePath});

  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: [
        _PhotoFrame(imagePath: imagePath, scanning: true),
        const SizedBox(height: AppSpacing.xl),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: AppSpacing.md),
            Text(AppStrings.readingCode, style: theme.textTheme.titleMedium),
          ],
        ),
      ],
    );
  }
}

// -------------------------------------------------------------- result ----

class _Result extends StatelessWidget {
  const _Result({super.key, required this.vm, required this.onJoin});

  final JoinClassViewModel vm;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final joinError = vm.errorMessage;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screen),
            children: [
              _PhotoFrame(imagePath: vm.imagePath, found: true),
              const SizedBox(height: AppSpacing.lg),
              _FoundCard(vm: vm),
              if (joinError != null) ...[
                const SizedBox(height: AppSpacing.lg),
                MessageCard(kind: MessageKind.error, title: joinError),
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
          child: Column(
            children: [
              PrimaryButton(
                key: const Key('joinScannedButton'),
                label: UiText.joinThisClass,
                loading: vm.isLoading,
                onPressed: onJoin,
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: vm.isLoading ? null : vm.resetScan,
                  child: const Text(UiText.scanAgain),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- failure ----

class _Failure extends StatelessWidget {
  const _Failure({super.key, required this.vm});

  final JoinClassViewModel vm;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: [
        if (vm.imagePath != null) ...[
          _PhotoFrame(imagePath: vm.imagePath),
          const SizedBox(height: AppSpacing.lg),
        ],
        MessageCard(
          kind: MessageKind.error,
          icon: Icons.qr_code_scanner,
          title: vm.scanError ?? AppStrings.noQrFound,
          actionLabel: AppStrings.tryAgain,
          onAction: vm.resetScan,
        ),
      ],
    );
  }
}

// --------------------------------------------------------- photo frame ----

/// The input image in a rounded frame. While [scanning] a line sweeps over
/// it; when [found] the frame is outlined in green.
class _PhotoFrame extends StatelessWidget {
  const _PhotoFrame({
    required this.imagePath,
    this.scanning = false,
    this.found = false,
  });

  final String? imagePath;
  final bool scanning;
  final bool found;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = context.statusColors;
    final path = imagePath;

    final Widget placeholder = ColoredBox(
      color: status.neutralContainer,
      child: Icon(Icons.image_outlined, size: 56, color: status.neutral),
    );

    return AspectRatio(
      aspectRatio: 4 / 3,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            // TODO(main-session): QrScanResult has no bounding box, so the
            // whole photo is outlined instead of the detected QR code.
            color: found ? status.success : status.outline,
            width: found ? 4 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (path == null)
              placeholder
            else
              Image.file(
                File(path),
                fit: BoxFit.cover,
                semanticLabel: UiText.scannedPhoto,
                errorBuilder: (_, _, _) => placeholder,
              ),
            if (scanning) _ScanLine(color: scheme.primary),
            if (found)
              Align(
                alignment: Alignment.topRight,
                child: Container(
                  margin: const EdgeInsets.all(10),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: status.fillSuccess,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.check, size: 20, color: status.onFill),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A horizontal line that moves up and down over the photo while the model
/// is reading it (an explicit, repeating animation).
class _ScanLine extends StatefulWidget {
  const _ScanLine({required this.color});

  final Color color;

  @override
  State<_ScanLine> createState() => _ScanLineState();
}

class _ScanLineState extends State<_ScanLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) => Align(
          // -1 is the top edge of the photo and +1 the bottom edge.
          alignment: Alignment(0, -1 + 2 * _controller.value),
          child: child,
        ),
        child: Container(
          height: 3,
          margin: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

/// The output of the model: the code it read, the class that code belongs
/// to and how long the on-device recognition took.
class _FoundCard extends StatelessWidget {
  const _FoundCard({required this.vm});

  final JoinClassViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = context.statusColors;
    final classRoom = vm.scannedClass;
    final latency = vm.latencyMs;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: status.successContainer,
        borderRadius: AppRadius.cardBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle, color: status.success),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  AppStrings.codeFound,
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          // The text that the model read from the image.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              vm.scannedCode ?? '',
              key: const Key('scannedCode'),
              style: AppTextStyles.code.copyWith(
                fontSize: 36,
                letterSpacing: 8,
                color: scheme.onSurface,
              ),
            ),
          ),
          if (classRoom != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(classRoom.name, style: theme.textTheme.titleMedium),
            Text(
              UiText.taughtBy(classRoom.teacherName),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.8),
              ),
            ),
          ],
          if (latency != null) ...[
            const SizedBox(height: AppSpacing.md),
            // Evidence for the report: on-device latency.
            Row(
              children: [
                Icon(
                  Icons.memory,
                  size: 16,
                  color: scheme.onSurface.withValues(alpha: 0.7),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    UiText.recognisedIn(latency),
                    key: const Key('scanLatency'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
