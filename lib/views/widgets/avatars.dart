import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Circle with the user's initials.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.initials, this.radius = 18});

  final String initials;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primary,
      child: Text(
        initials,
        // The initials never grow with the system font size: they must stay
        // inside the circle.
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: scheme.onPrimary,
          fontSize: radius * 0.8,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// App bar action: the user's first name and avatar. Opens the profile.
class ProfileAction extends StatelessWidget {
  const ProfileAction({
    super.key,
    required this.firstName,
    required this.initials,
    required this.onTap,
    required this.tooltip,
  });

  final String firstName;
  final String initials;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.chip),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSizes.touchTarget,
              minWidth: AppSizes.touchTarget,
              maxWidth: 180,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      firstName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  const SizedBox(width: 8),
                  UserAvatar(initials: initials),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
