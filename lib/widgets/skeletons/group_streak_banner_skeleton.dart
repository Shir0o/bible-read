import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../skeleton.dart';

/// Placeholder for the Group Streak banner: same card shape and height as the
/// loaded row, so the swap does not shift the page.
class GroupStreakBannerSkeleton extends StatelessWidget {
  const GroupStreakBannerSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: AppSpacing.horizontal,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gap16,
          vertical: AppSpacing.gap12,
        ),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppSpacing.rCard),
          border: Border.all(color: AppColors.of(context).border),
        ),
        child: const Row(
          children: [
            Skeleton(width: 20, height: 20, shape: CircleBorder()),
            SizedBox(width: AppSpacing.gap12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: 84, height: 10),
                SizedBox(height: AppSpacing.gap6),
                Skeleton(width: 140, height: 16),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
