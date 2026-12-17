import 'package:flutter/material.dart';
import 'common_styles.dart';
import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';

import '../models/group.dart';
import '../models/group_member_progress.dart';
import '../services/group_service.dart';
import 'member_presence_stack.dart';

class GroupCard extends StatelessWidget {
  final Group group;
  final GroupService groupService;
  final VoidCallback onTap;

  /// Opens the group's reading schedule directly (issue #721). When provided,
  /// a "View schedule" affordance is shown so the schedule is reachable without
  /// going through the group's Edit flow.
  final VoidCallback? onViewSchedule;

  const GroupCard({
    super.key,
    required this.group,
    required this.groupService,
    required this.onTap,
    this.onViewSchedule,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return StreamBuilder<List<GroupMemberProgressData>>(
      stream: groupService.memberOverallCompletion(group.id),
      builder: (context, snapshot) {
        final members = snapshot.data ?? [];
        final double groupCompletion = members.isEmpty
            ? 0.0
            : members.map((m) => m.completion).reduce((a, b) => a + b) /
                members.length;

        return FutureBuilder<List<String>>(
          future: groupService.fetchTodaysChapters(group.id),
          builder: (context, chapterSnap) {
            final l10n = context.l10n;
            final chapters = chapterSnap.data ?? [];
            final String readingText = chapters.isEmpty
                ? l10n.groupCardNoReading
                : l10n.groupCardReading(
                    chapters.map(context.bibleRef).join(', '));
            final String dailyGoalText = chapters.isEmpty
                ? l10n.groupCardNoDailyGoal
                : l10n.groupCardDailyGoal(chapters.length);

            return Semantics(
              label: l10n.groupCardSemantics(
                group.name,
                readingText,
                (groupCompletion * 100).toInt(),
              ),
              button: true,
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.gap16),
                child: Material(
                  color: colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.3,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.rCard),
                    side: BorderSide(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.1),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.gap20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      group.name,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: AppSpacing.gap4),
                                    Text(
                                      readingText,
                                      style:
                                          theme.textTheme.bodyMedium?.copyWith(
                                        color: colorScheme.primary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.gap16),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${(groupCompletion * 100).toInt()}%',
                                    style: theme.textTheme.headlineSmall
                                        ?.copyWith(color: colorScheme.primary),
                                  ),
                                  Text(
                                    l10n.groupCardGroupGoal,
                                    style: theme.textTheme.labelSmall,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.gap16),
                          // Progress Bar
                          ClipRRect(
                            borderRadius:
                                BorderRadius.circular(AppSpacing.rChip),
                            child: LinearProgressIndicator(
                              value: groupCompletion,
                              minHeight: 8,
                              backgroundColor:
                                  colorScheme.surfaceContainerHighest,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                colorScheme.primary,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.gap16),
                          // Footer
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                dailyGoalText,
                                style: theme.textTheme.labelSmall,
                              ),
                              // Member Stack
                              MemberPresenceStack(members: members),
                            ],
                          ),
                          if (onViewSchedule != null) ...[
                            const SizedBox(height: AppSpacing.gap8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: onViewSchedule,
                                icon: Icon(
                                  Icons.calendar_today_outlined,
                                  size: 16,
                                  color: colorScheme.primary,
                                ),
                                label: Text(
                                  l10n.groupCardViewSchedule,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: colorScheme.primary,
                                  ),
                                ),
                                style: AppButtonStyles.compactText(context),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
