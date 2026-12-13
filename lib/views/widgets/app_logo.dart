import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// The ClassTrack mark: a location pin with a check mark inside, on a
/// rounded primary tile.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 88});

  final double size;

  @override
  Widget build(BuildContext context) {
    final status = context.statusColors;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: status.fillPrimary,
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Icon(
          Icons.where_to_vote_rounded,
          size: size * 0.6,
          color: status.onFill,
        ),
      ),
    );
  }
}
