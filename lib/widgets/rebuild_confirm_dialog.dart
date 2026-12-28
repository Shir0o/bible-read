// Confirmation shown before an owner's Reschedule rewrites the Group schedule
// (ADR-0007): it changes dates for people who are not in the room. Triggered by
// `adjustSharedPace` before anything is written.
import 'package:flutter/material.dart';

import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';
import '../models/group_schedule.dart';
import '../services/plan_pace.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import 'group_plan_keys.dart';
import 'plan_day_list.dart';
import 'web_page_parts.dart';

/// Opens the Reschedule confirmation. Returns true if the owner confirmed.
Future<bool> showRebuildConfirmDialog({
  required BuildContext context,
  required List<GroupSchedule> oldDays,
  required List<GroupSchedule> newDays,
  required Set<String> completedDateIds,
}) async {
  Widget dialog(BuildContext context) => _RebuildConfirmDialog(
        oldDays: oldDays,
        newDays: newDays,
        completedDateIds: completedDateIds,
      );
  final result = Breakpoints.web
      ? await showWebDialog<bool>(context: context, builder: dialog)
      : await showDialog<bool>(
          context: context,
          barrierColor: AppColors.of(context).scrim,
          builder: dialog,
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
    final bodyStyle = Breakpoints.web
        ? textTheme.bodyLarge?.copyWith(fontSize: 16)
        : textTheme.bodyMedium;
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

    final body = Column(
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
            style: bodyStyle,
          ),
          const SizedBox(height: AppSpacing.gap12),
        ],
        Text(l10n.rebuildConfirmEveryone, style: bodyStyle),
        const SizedBox(height: AppSpacing.gap12),
        Text(
          example == null
              ? l10n.rebuildConfirmMarksKept
              : l10n.rebuildConfirmMarksKeptLike(context.bibleRef(example)),
          style: bodyStyle,
        ),
        if (leaving.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.gap16),
          Text(
            _booksLeavingLine(context, leaving),
            style: bodyStyle?.copyWith(
              color: colorScheme.error,
            ),
          ),
        ],
      ],
    );
    final cancelLabel = Text(l10n.rebuildConfirmCancel);
    void cancel() => Navigator.pop(context, false);
    final accept = FilledButton(
      key: GroupPlanKeys.rebuildConfirmAccept,
      style: Breakpoints.web ? webButton(48) : null,
      onPressed: () => Navigator.pop(context, true),
      child: Text(l10n.rebuildConfirmAccept),
    );

    if (Breakpoints.web) {
      return Column(
        key: GroupPlanKeys.rebuildConfirmDialog,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.rebuildConfirmTitle,
              style: webSerif(context, 26),
            ),
          ),
          const SizedBox(height: AppSpacing.gap12),
          body,
          const SizedBox(height: AppSpacing.gap24),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.gap12,
            runSpacing: AppSpacing.gap12,
            children: [
              OutlinedButton(
                style: webButton(48),
                onPressed: cancel,
                child: cancelLabel,
              ),
              accept,
            ],
          ),
        ],
      );
    }
    return AlertDialog(
      key: GroupPlanKeys.rebuildConfirmDialog,
      title: Text(l10n.rebuildConfirmTitle),
      content: SingleChildScrollView(child: body),
      actions: [
        TextButton(onPressed: cancel, child: cancelLabel),
        accept,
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
