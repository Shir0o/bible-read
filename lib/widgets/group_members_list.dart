import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'skeleton_loader.dart';
import 'skeletons/list_rows_skeleton.dart';
import '../models/group_member_progress.dart';
import '../services/group_service.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';

/// A list of members in a reading group with their completion status for a specific date.
class GroupMembersList extends StatelessWidget {
  final String groupId;
  final GroupService groupService;
  final DateTime currentDate;

  const GroupMembersList({
    super.key,
    required this.groupId,
    required this.groupService,
    required this.currentDate,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(context.l10n.groupMembersTitle,
                style: theme.textTheme.titleMedium),
            StreamBuilder<List<GroupMemberProgressData>>(
              stream: groupService.memberDailyCompletion(
                groupId,
                date: currentDate,
              ),
              builder: (context, snapshot) {
                final count = snapshot.data?.length ?? 0;
                return Text(
                  context.l10n.groupMembersListCount(count),
                  style: theme.textTheme.labelSmall,
                );
              },
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gap12),
        Container(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(AppSpacing.rCard),
            border: Border.all(
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.1),
            ),
            boxShadow: AppSpacing.cardShadow(context),
          ),
          child: StreamBuilder<List<GroupMemberProgressData>>(
            stream: groupService.memberDailyCompletion(
              groupId,
              date: currentDate,
            ),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(AppSpacing.gap16),
                  child: Text(context.l10n.groupMembersLoadFailed),
                );
              }
              return SnapshotSkeleton<List<GroupMemberProgressData>>(
                snapshot: snapshot,
                skeleton: const ListRowsSkeleton(),
                builder: (context, members) {
                  if (members.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(AppSpacing.gap16),
                      child: Text(context.l10n.groupMembersListNoMembers),
                    );
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: members.length,
                    separatorBuilder: (context, index) => Divider(
                      color:
                          colorScheme.onSurfaceVariant.withValues(alpha: 0.1),
                      height: 1,
                    ),
                    itemBuilder: (context, index) {
                      final member = members[index];
                      final isRead = member.completion >= 1.0;
                      final statusText = isRead
                          ? context.l10n.groupMembersReadToday
                          : context.l10n.groupMembersListNotYet;

                      return Semantics(
                        label: '${member.name}, $statusText',
                        container: true,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.gap16),
                          child: Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color:
                                        colorScheme.onSurfaceVariant.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                ),
                                child: ClipOval(
                                  child: member.photoUrl != null
                                      ? CachedNetworkImage(
                                          imageUrl: member.photoUrl!,
                                          fit: BoxFit.cover,
                                          placeholder: (context, url) =>
                                              const Icon(Icons.person),
                                          errorWidget: (context, url, error) =>
                                              const Icon(Icons.person),
                                        )
                                      : const Icon(Icons.person),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.gap16),
                              Expanded(
                                child: Semantics(
                                  excludeSemantics: true,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        member.name,
                                        style:
                                            theme.textTheme.bodyLarge?.copyWith(
                                          fontWeight: FontWeight.w500,
                                          color: isRead
                                              ? colorScheme.onSurface
                                              : colorScheme.onSurface
                                                  .withValues(
                                                  alpha: 0.8,
                                                ),
                                        ),
                                      ),
                                      Text(
                                        statusText,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: isRead
                                              ? colorScheme.primary
                                              : colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Tooltip(
                                message: isRead
                                    ? context
                                        .l10n.groupMembersListCompletedTooltip
                                    : context
                                        .l10n.groupMembersListNotReadTooltip,
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isRead
                                        ? colorScheme.primary
                                            .withValues(alpha: 0.2)
                                        : Colors.transparent,
                                    border: isRead
                                        ? null
                                        : Border.all(
                                            color:
                                                colorScheme.outline.withValues(
                                              alpha: 0.3,
                                            ),
                                          ),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      isRead
                                          ? Icons.check
                                          : Icons.hourglass_empty,
                                      size: 18,
                                      color: isRead
                                          ? colorScheme.primary
                                          : colorScheme.outline.withValues(
                                              alpha: 0.5,
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
