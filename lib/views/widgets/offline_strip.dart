import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Thin amber bar under the app bar: "No internet connection".
/// It slides open and closed when [visible] changes.
class OfflineStrip extends StatelessWidget {
  const OfflineStrip({super.key, required this.visible, required this.message});

  final bool visible;
  final String message;

  @override
  Widget build(BuildContext context) {
    final status = context.statusColors;
    return AnimatedSize(
      duration: AppDurations.fast,
      alignment: Alignment.topCenter,
      child: !visible
          ? const SizedBox(width: double.infinity)
          : Semantics(
              liveRegion: true,
              child: Container(
                width: double.infinity,
                color: status.warningFill,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screen,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.wifi_off, size: 16, color: AppColors.text),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        message,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: AppColors.text,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
