import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/group.dart';
import '../services/group_streak_service.dart';
import '../theme/app_theme.dart';
import 'skeleton_loader.dart';
import 'skeletons/group_streak_banner_skeleton.dart';

/// Aggregate Group Streak for [group]: consecutive reading days at least one
/// member has Shown up, rest days skipped. Never names who did or did not show
/// up.
class GroupStreakBanner extends StatefulWidget {
  final Group group;
  final DateTime today;
  final GroupStreakService streakService;

  const GroupStreakBanner({
    super.key,
    required this.group,
    required this.today,
    required this.streakService,
  });

  @override
  State<GroupStreakBanner> createState() => _GroupStreakBannerState();
}

class _GroupStreakBannerState extends State<GroupStreakBanner> {
  late Stream<int> _streak;

  @override
  void initState() {
    super.initState();
    _streak = _start();
  }

  @override
  void didUpdateWidget(covariant GroupStreakBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.group.id != widget.group.id ||
        oldWidget.today != widget.today ||
        oldWidget.streakService != widget.streakService) {
      _streak = _start();
    }
  }

  Stream<int> _start() => widget.streakService.watchStreak(
        widget.group,
        today: widget.today,
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: _streak,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const SizedBox.shrink();
        return SnapshotSkeleton<int>(
          snapshot: snapshot,
          skeleton: const GroupStreakBannerSkeleton(),
          builder: (context, streak) => _Content(streak: streak),
        );
      },
    );
  }
}

class _Content extends StatelessWidget {
  final int streak;

  const _Content({required this.streak});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;
    final countText =
        streak > 0 ? l10n.groupStreakDays(streak) : l10n.groupStreakStart;

    return Padding(
      padding: AppSpacing.horizontal,
      child: Container(
        key: const Key('group-streak-banner'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gap16,
          vertical: AppSpacing.gap12,
        ),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppSpacing.rCard),
          border: Border.all(color: AppColors.of(context).border),
        ),
        child: Row(
          children: [
            Icon(
              Icons.groups_outlined,
              size: 20,
              color: colorScheme.primary,
            ),
            const SizedBox(width: AppSpacing.gap12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.groupStreakLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.gap4),
                  Text(
                    countText,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
