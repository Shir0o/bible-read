import 'package:flutter/material.dart';
import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';
import 'common_styles.dart';
import 'plan_day_list.dart';
import '../theme/app_theme.dart';

import '../services/catch_up_engine.dart';

/// Compact, engine-driven preview of a reading plan's schedule.
///
/// Shows a small window of readings centered on where the user would resume
/// (first missed → current → first upcoming), with a pace/finish-date summary
/// header and an optional "View full schedule" action. Driven entirely by a
/// [CatchUpStatus] so it is cadence-agnostic and reusable for both personal
/// (daily) and group (weekly/irregular) plans.
class SchedulePreview extends StatelessWidget {
  /// Computed schedule + status from [CatchUpEngine].
  final CatchUpStatus status;

  /// Heading shown above the preview (e.g. the plan title or "Preview").
  final String title;

  /// When non-null, a "View full schedule" button is shown that invokes this.
  final VoidCallback? onViewFull;

  /// Number of readings to show in the windowed preview.
  final int windowSize;

  const SchedulePreview({
    super.key,
    required this.status,
    required this.title,
    this.onViewFull,
    this.windowSize = 5,
  });

  String _formatDate(BuildContext context, DateTime date) =>
      formatPlanDateShort(date, planDateLocale(context));

  String _formatDayOfWeek(BuildContext context, DateTime date) =>
      formatPlanWeekday(date, planDateLocale(context));

  /// Inclusive readings-per-week estimate derived purely from entry dates, so
  /// it is correct for daily and weekly cadences alike.
  String _paceText(AppLocalizations l10n) {
    final entries = status.entries;
    if (entries.isEmpty) return '';
    if (entries.length == 1) return l10n.schedulePreviewOneReading;
    final spanDays =
        entries.last.date.difference(entries.first.date).inDays.abs();
    if (spanDays == 0) return l10n.schedulePreviewReadingCount(entries.length);
    final perWeek = entries.length / (spanDays / 7);
    final rounded = perWeek >= 1 ? perWeek.round() : 1;
    return l10n.schedulePreviewPerWeek(rounded);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final entries = status.entries;
    final l10n = context.l10n;

    if (entries.isEmpty) {
      return const SizedBox.shrink();
    }

    // Center a window on the resume index, clamped to list bounds.
    final resume = status.resumeIndex >= 0 ? status.resumeIndex : 0;
    final count = entries.length;
    final window = windowSize.clamp(1, count);
    var start = resume - (window ~/ 2);
    if (start < 0) start = 0;
    if (start + window > count) start = count - window;
    final end = start + window;
    final earlierHidden = start;
    final laterHidden = count - end;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.gap20),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(context),
          const SizedBox(height: AppSpacing.gap16),
          if (earlierHidden > 0)
            _buildEllipsis(
                context, l10n.schedulePreviewEarlierHidden(earlierHidden)),
          for (var i = start; i < end; i++)
            _buildRow(context, entries[i], status.statuses[i]),
          if (laterHidden > 0)
            _buildEllipsis(
                context, l10n.schedulePreviewLaterHidden(laterHidden)),
          if (onViewFull != null) ...[
            const SizedBox(height: AppSpacing.gap4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onViewFull,
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: Text(l10n.schedulePreviewViewFull),
                style: AppButtonStyles.compactText(context),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final entries = status.entries;
    final first = entries.first.date;
    final last = entries.last.date;
    final l10n = context.l10n;

    // Gentle status line: caught up vs. how many readings behind.
    final String statusLine;
    final Color statusColor;
    if (status.inStep) {
      statusLine = l10n.schedulePreviewOnTrack;
      statusColor = colorScheme.primary;
    } else if (status.behindCount > 0) {
      final n = status.behindCount;
      statusLine = l10n.schedulePreviewToRevisit(n);
      statusColor = colorScheme.tertiary;
    } else {
      statusLine = l10n.schedulePreviewReadingCount(entries.length);
      statusColor = colorScheme.onSurfaceVariant;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: AppSpacing.gap4),
        Text(
          l10n.schedulePreviewSummary(entries.length, _paceText(l10n)),
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.gap2),
        Text(
          l10n.schedulePreviewDateRange(
            _formatDate(context, first),
            _formatDate(context, last),
            '${last.year}',
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.outline,
          ),
        ),
        const SizedBox(height: AppSpacing.gap6),
        Text(
          statusLine,
          style: theme.textTheme.labelMedium?.copyWith(
            color: statusColor,
          ),
        ),
      ],
    );
  }

  Widget _buildEllipsis(BuildContext context, String label) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.gap4, horizontal: AppSpacing.gap4),
      child: Text(
        '··· $label',
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.outline,
        ),
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    ScheduleEntry entry,
    ReadingStatus readingStatus,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final isDone = readingStatus == ReadingStatus.done;
    final isCurrent = readingStatus == ReadingStatus.current;
    final isMissed = readingStatus == ReadingStatus.missed;

    // Gentle palette — no red. Missed uses tertiary (gold/amber).
    final Color accent = isCurrent
        ? colorScheme.primary
        : isMissed
            ? colorScheme.tertiary
            : colorScheme.onSurfaceVariant;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.gap8),
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gap12, vertical: AppSpacing.gap12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppSpacing.rInset),
        border: isCurrent
            ? Border.all(color: colorScheme.primary.withValues(alpha: 0.5))
            : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _formatDate(context, entry.date),
                  style: theme.textTheme.labelSmall?.copyWith(color: accent),
                ),
                Text(
                  _formatDayOfWeek(context, entry.date),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: accent.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.gap12),
          Expanded(
            child: Text(
              entry.readings.map(context.bibleRef).join(', '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurface.withValues(alpha: 0.85),
                decoration: isDone ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.gap8),
          _buildStatusMarker(context, readingStatus),
        ],
      ),
    );
  }

  Widget _buildStatusMarker(BuildContext context, ReadingStatus s) {
    final colorScheme = Theme.of(context).colorScheme;
    switch (s) {
      case ReadingStatus.done:
        return Icon(Icons.check_circle, color: colorScheme.primary, size: 20);
      case ReadingStatus.current:
        return Icon(
          Icons.add_circle_outline,
          color: colorScheme.primary,
          size: 20,
        );
      case ReadingStatus.missed:
        // Dashed gold ring — "to revisit", gentle.
        return Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: colorScheme.tertiary.withValues(alpha: 0.7),
              width: 2,
            ),
          ),
        );
      case ReadingStatus.upcoming:
        return Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: colorScheme.outline.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
        );
    }
  }
}
