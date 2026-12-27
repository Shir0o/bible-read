// Confirmation shown before an owner's Reschedule rewrites the Group schedule
// (ADR-0007): it changes dates for people who are not in the room. Triggered by
// `adjustSharedPace` before anything is written.
import 'package:flutter/material.dart';

import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';
import '../models/group_schedule.dart';
import '../services/plan_pace.dart';
import '../theme/app_theme.dart';
import 'group_plan_keys.dart';
import 'plan_day_list.dart';

/// Opens the Reschedule confirmation. Returns true if the owner confirmed.
Future<bool> showRebuildConfirmDialog({
  required BuildContext context,
  required List<GroupSchedule> oldDays,
  required List<GroupSchedule> newDays,
  required Set<String> completedDateIds,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: AppColors.of(context).scrim,
    builder: (context) => _RebuildConfirmDialog(
      oldDays: oldDays,
      newDays: newDays,
      completedDateIds: completedDateIds,
    ),
  );
  return result ?? false;
}

class _RebuildConfirmDialog extends StatelessWidget {
  final List<GroupSchedule> oldDays;
  final List<GroupSchedule> newDays;
  final Set<String> completedDateIds;

  const _RebuildConfirmDialog({
    required this.oldDays,
    required this.newDays,
    required this.completedDateIds,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = AppTheme.uiTextTheme(theme.textTheme);
    final l10n = context.l10n;

    final completed = [
      for (final day in oldDays)
        if (completedDateIds.contains(PlanPace.dateId(day.date))) day,
    ]..sort((a, b) => a.date.compareTo(b.date));
    final read = {for (final day in completed) ...day.chapters};
    final ahead = [
      for (final day in newDays)
        if (day.chapters.any((c) => !read.contains(c))) day,
    ]..sort((a, b) => a.date.compareTo(b.date));

    final finishedChapters = [for (final day in completed) ...day.chapters];
    final example = finishedChapters.firstOrNull;

    final leaving = _leavingByBook();

    return AlertDialog(
      key: GroupPlanKeys.rebuildConfirmDialog,
      title: Text(l10n.rebuildConfirmTitle),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (ahead.isNotEmpty) ...[
              Text(
                l10n.rebuildConfirmLeadInFinishing(
                  context.bibleRef(
                    ahead.first.chapters.firstWhere((c) => !read.contains(c)),
                  ),
                  ahead.length,
                  formatPlanDateShort(ahead.last.date, planDateLocale(context)),
                ),
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.gap12),
            ],
            Text(l10n.rebuildConfirmEveryone, style: textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.gap12),
            Text(
              example == null
                  ? l10n.rebuildConfirmMarksKept
                  : l10n.rebuildConfirmMarksKeptLike(context.bibleRef(example)),
              style: textTheme.bodyMedium,
            ),
            if (leaving.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.gap16),
              Text(
                _booksLeavingLine(context, leaving),
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.rebuildConfirmCancel),
        ),
        FilledButton(
          key: GroupPlanKeys.rebuildConfirmAccept,
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.rebuildConfirmAccept),
        ),
      ],
    );
  }

  /// Chapters the new schedule no longer holds, counted per book and sorted
  /// by count.
  List<MapEntry<String, int>> _leavingByBook() {
    final kept = {for (final day in newDays) ...day.chapters};
    final totals = <String, int>{};
    for (final ref in {for (final day in oldDays) ...day.chapters}) {
      if (kept.contains(ref)) continue;
      final space = ref.lastIndexOf(' ');
      final book = space <= 0 ? ref : ref.substring(0, space);
      totals.update(book, (n) => n + 1, ifAbsent: () => 1);
    }
    return totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  String _booksLeavingLine(
    BuildContext context,
    List<MapEntry<String, int>> entries,
  ) {
    final l10n = context.l10n;
    if (entries.length == 1) {
      final e = entries.first;
      return l10n.rebuildConfirmOneBookLeaving(
          e.value, context.bibleRef(e.key));
    }
    final formatted = entries
        .map((e) =>
            l10n.rebuildConfirmBookChapters(e.value, context.bibleRef(e.key)))
        .toList();
    final last = formatted.removeLast();
    return l10n.rebuildConfirmBooksLeaving(formatted.join(', '), last);
  }
}
