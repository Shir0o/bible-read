// Dialog shown on save when a group's plan is about to change in a way that
// drops books from the schedule. The plan can keep a member's existing ticks
// alive (Phase 5a/5b remap by chapter reference), but the dialog still has
// to name what is leaving so the owner makes the call with eyes open.
//
// Triggered from the edit page only when the new plan actually differs and
// at least one member has progress on a chapter that is no longer in the
// plan. A trivial save with no real change skips this dialog outright.
import 'package:flutter/material.dart';

import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';
import '../models/group_plan_config.dart';
import '../models/group_schedule.dart';
import '../services/progress_remap.dart';
import '../services/schedule_generator.dart';
import '../theme/app_theme.dart';
import 'group_plan_keys.dart';
import 'plan_day_list.dart';

/// Opens the rebuild confirmation. Returns true if the owner confirmed.
Future<bool> showRebuildConfirmDialog({
  required BuildContext context,
  required GroupPlanDraft oldDraft,
  required GroupPlanDraft newDraft,
  required List<GroupSchedule> newDays,
  required ProgressRemap remap,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: AppColors.of(context).scrim,
    builder: (context) => _RebuildConfirmDialog(
      oldDraft: oldDraft,
      newDraft: newDraft,
      newDays: newDays,
      remap: remap,
    ),
  );
  return result ?? false;
}

class _RebuildConfirmDialog extends StatelessWidget {
  final GroupPlanDraft oldDraft;
  final GroupPlanDraft newDraft;
  final List<GroupSchedule> newDays;
  final ProgressRemap remap;

  const _RebuildConfirmDialog({
    required this.oldDraft,
    required this.newDraft,
    required this.newDays,
    required this.remap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = AppTheme.uiTextTheme(theme.textTheme);

    final newPlan = ScheduleGenerator.planFromDraft(newDraft);
    final totalDroppedRefs = _totalDroppedRefs();
    final droppedByBook = _aggregateDroppedByBook();
    final l10n = context.l10n;

    return AlertDialog(
      key: GroupPlanKeys.rebuildConfirmDialog,
      title: Text(l10n.rebuildConfirmTitle),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _leadIn(context, newPlan),
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.gap12),
            Text(
              l10n.rebuildConfirmProgressKept,
              style: textTheme.bodyMedium,
            ),
            if (droppedByBook.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.gap16),
              Text(
                _booksLeavingLine(context, droppedByBook),
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.error,
                ),
              ),
              const SizedBox(height: AppSpacing.gap4),
              Text(
                _chaptersLeavingLine(l10n, totalDroppedRefs),
                style: textTheme.bodySmall,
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

  String _leadIn(BuildContext context, GeneratedPlan newPlan) {
    final l10n = context.l10n;
    final start = newDraft.startRef.isEmpty
        ? l10n.rebuildConfirmChapterOne
        : context.bibleRef(newDraft.startRef);
    final dayCount = newPlan.days.length;
    final finish = newPlan.finishesOn;
    if (finish == null) {
      return l10n.rebuildConfirmLeadIn(start, dayCount);
    }
    return l10n.rebuildConfirmLeadInFinishing(
      start,
      dayCount,
      formatPlanDateShort(finish, planDateLocale(context)),
    );
  }

  /// Books dropped across the whole group, sorted by chapter count.
  List<MapEntry<String, int>> _aggregateDroppedByBook() {
    final totals = <String, int>{};
    remap.droppedByBook.forEach((_, byBook) {
      byBook.forEach((book, count) {
        totals.update(book, (n) => n + count, ifAbsent: () => count);
      });
    });
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }

  int _totalDroppedRefs() {
    var total = 0;
    remap.droppedByBook.forEach((_, byBook) {
      byBook.forEach((_, count) {
        total += count;
      });
    });
    return total;
  }

  String _booksLeavingLine(
    BuildContext context,
    List<MapEntry<String, int>> entries,
  ) {
    final l10n = context.l10n;
    if (entries.isEmpty) return '';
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

  String _chaptersLeavingLine(AppLocalizations l10n, int total) {
    if (total == 0) return '';
    return l10n.rebuildConfirmChaptersLeaving(total);
  }
}
