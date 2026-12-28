import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../theme/breakpoints.dart';
import '../skeleton.dart';

/// The "Times through" card shell with skeleton bars in place of the three
/// count boxes, shown while the read-through ledger is still loading. The
/// card's title stays visible, per the app's skeleton convention.
class ReadThroughCardSkeleton extends StatelessWidget {
  const ReadThroughCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final appColors = AppColors.of(context);

    return Padding(
      padding: Breakpoints.web ? EdgeInsets.zero : AppSpacing.horizontal,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppSpacing.rCard),
          border: Border.all(color: appColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.readThroughSkeletonTimesThrough,
                    style: textTheme.titleLarge,
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.gap12),
            Row(
              children: const [
                Expanded(child: _CountBox(accented: true)),
                SizedBox(width: AppSpacing.gap8),
                Expanded(child: _CountBox()),
                SizedBox(width: AppSpacing.gap8),
                Expanded(child: _CountBox()),
              ],
            ),
            const SizedBox(height: AppSpacing.gap16),
            const Skeleton(width: double.infinity, height: 38),
            const SizedBox(height: AppSpacing.gap12),
            const Skeleton(width: double.infinity, height: 20),
          ],
        ),
      ),
    );
  }
}

class _CountBox extends StatelessWidget {
  final bool accented;

  const _CountBox({this.accented = false});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gap12, vertical: AppSpacing.gap12),
      decoration: BoxDecoration(
        color: accented
            ? AppColors.of(context).accentSoft
            : colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.rInset),
        border: Border.all(
          color: accented
              ? colorScheme.tertiary.withValues(alpha: 0.28)
              : AppColors.of(context).border,
        ),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Skeleton(width: 44, height: 24),
          SizedBox(height: AppSpacing.gap8),
          Skeleton(width: 72, height: 12),
        ],
      ),
    );
  }
}
