import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';

import '../services/catch_up_engine.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';

/// Gentle, tappable behind/on-track status row driven by a [CatchUpStatus].
///
/// Surfaced high on Home, Journey and Community (issue #720) so the catch-up
/// state the engine already computes is visible where it's useful. Tapping
/// opens the relevant schedule via [onTap].
///
/// Palette is intentionally gentle — gold (`tertiary`) for "behind", quiet
/// muted text for "on track". No red, no "overdue" framing — matching
/// `SchedulePreview`'s tone.
class CatchUpStatusRow extends StatelessWidget {
  /// Computed schedule + status from [CatchUpEngine].
  final CatchUpStatus status;

  /// Invoked when the row is tapped — should open the plan's schedule.
  final VoidCallback onTap;

  /// Leading label shown on the on-track variant. Defaults to "You're on track".
  final String? onTrackLabel;

  /// Supporting subtitle shown on the on-track variant (second line).
  /// Defaults to "View your schedule".
  final String? onTrackAction;

  /// Supporting subtitle shown on the behind variant (second line). The gentle,
  /// no-pressure catch-up invitation from the design — "any order, no rush".
  final String? behindSubtitle;

  const CatchUpStatusRow({
    super.key,
    required this.status,
    required this.onTap,
    this.onTrackLabel,
    this.onTrackAction,
    this.behindSubtitle,
  });

  @override
  Widget build(BuildContext context) {
    // Nothing to show when there's no schedule at all.
    if (status.entries.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;
    final behind = status.behindCount;
    final isBehind = behind > 0;

    // Gold "behind" accent vs. quiet muted "on track" — no red, no alarm.
    final web = Breakpoints.web;
    final Color accent = !isBehind
        ? colorScheme.onSurface
        : web
            ? colorScheme.onTertiaryContainer
            : colorScheme.tertiary;
    final String title = isBehind
        ? l10n.catchUpReadingsBehind(behind)
        : onTrackLabel ?? l10n.catchUpOnTrack;
    final String subtitle = isBehind
        ? behindSubtitle ?? l10n.catchUpBehindSubtitle
        : onTrackAction ?? l10n.catchUpViewSchedule;

    // Leading rounded tile — a small leaf for "behind" (growth, not failure),
    // a calendar for "on track". Matches the design's PlanScheduleRow.
    final Widget leadingTile = Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: isBehind ? colorScheme.tertiary : colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.rChip),
        border: isBehind
            ? null
            : Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
      ),
      alignment: Alignment.center,
      child: Icon(
        isBehind ? Icons.eco_outlined : Icons.calendar_today_outlined,
        size: AppSpacing.iconSm,
        color: isBehind ? colorScheme.onTertiary : colorScheme.primary,
      ),
    );

    return Material(
      color: isBehind
          ? colorScheme.tertiaryContainer.withValues(alpha: web ? 1 : 0.35)
          : colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      borderRadius: BorderRadius.circular(AppSpacing.rInset),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gap12, vertical: AppSpacing.gap12),
          child: Row(
            children: [
              leadingTile,
              const SizedBox(width: AppSpacing.gap12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: accent,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.gap2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.gap8),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: isBehind ? colorScheme.tertiary : colorScheme.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
