import 'package:flutter/material.dart';

import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';
import '../models/group_schedule.dart';
import 'common_styles.dart';
import '../theme/app_theme.dart';

/// List tile displaying a group's reading assignment for a single day.
class ScheduleItemTile extends StatelessWidget {
  /// Schedule entry to display.
  final GroupSchedule schedule;

  /// Callback when the edit button is tapped.
  final VoidCallback? onEdit;

  /// Callback when the delete button is tapped.
  final VoidCallback? onDelete;

  /// Whether the current user has marked this date as read.
  final bool? currentUserRead;

  /// Toggle handler to mark/unmark as read for the current user.
  final ValueChanged<bool>? onToggleRead;

  /// Indices of chapters the current user has checked for this date.
  final Set<int>? checkedChapters;

  /// Called when a chapter at [index] is toggled.
  final void Function(int index, bool value)? onToggleChapter;

  /// Callback when the tile is tapped.
  final VoidCallback? onTap;

  /// Creates a [ScheduleItemTile].
  const ScheduleItemTile({
    super.key,
    required this.schedule,
    this.onEdit,
    this.onDelete,
    this.currentUserRead,
    this.onToggleRead,
    this.checkedChapters,
    this.onToggleChapter,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dateString = schedule.date.toIso8601String().split('T').first;
    final actions = <Widget>[];
    if (onEdit != null) {
      actions.add(
        IconButton(
          icon: const Icon(Icons.edit),
          tooltip: context.l10n.scheduleItemTileEdit,
          onPressed: onEdit,
        ),
      );
    }
    if (onDelete != null) {
      actions.add(
        IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: context.l10n.scheduleItemTileDelete,
          onPressed: onDelete,
        ),
      );
    }
    if (onToggleRead != null && currentUserRead != null) {
      actions.add(
        Checkbox(
          value: currentUserRead,
          onChanged: (v) => onToggleRead?.call(v ?? false),
        ),
      );
    }

    final showPerChapter = checkedChapters != null && onToggleChapter != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CommonStyles.buildTappableCard(
          context: context,
          onTap: onTap,
          margin: const EdgeInsets.symmetric(vertical: AppSpacing.gap4),
          child: ListTile(
            title: Text(dateString),
            subtitle: showPerChapter
                ? null
                : Text(schedule.chapters.map(context.bibleRef).join(', ')),
            contentPadding: EdgeInsets.zero,
            trailing: actions.isEmpty
                ? null
                : Row(mainAxisSize: MainAxisSize.min, children: actions),
          ),
        ),
        if (showPerChapter)
          Padding(
            padding: const EdgeInsets.only(
                left: AppSpacing.gap16,
                right: AppSpacing.gap16,
                bottom: AppSpacing.gap8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSpacing.gap8),
                for (int i = 0; i < schedule.chapters.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.gap6),
                    child: FilterChip(
                      label: Text(context.bibleRef(schedule.chapters[i])),
                      selected: checkedChapters!.contains(i),
                      onSelected: (v) => onToggleChapter!(i, v),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
