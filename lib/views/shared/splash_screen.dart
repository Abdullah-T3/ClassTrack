import 'package:flutter/material.dart';

import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/app_logo.dart';

/// B1. Shown while the app checks whether the user is signed in and loads
/// their role. No buttons.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            children: [
              const Spacer(flex: 3),
              const AppLogo(size: 104),
              const SizedBox(height: AppSpacing.xl),
              Text(AppStrings.appName, style: theme.textTheme.headlineSmall),
              const Spacer(flex: 3),
              const SizedBox.square(
                dimension: 28,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
