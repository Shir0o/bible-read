import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import 'skeleton_loader.dart';
import 'skeletons/list_rows_skeleton.dart';
import '../models/group_member_progress.dart';
import 'section_header.dart';
import 'group_member_progress.dart';

/// Displays the list of members for a group.
class GroupMembersSection extends StatelessWidget {
  /// Stream of member progress values.
  final Stream<List<GroupMemberProgressData>> membersStream;

  /// Title for the section header; "Members" (translated) when null.
  final String? title;

  const GroupMembersSection({
    super.key,
    required this.membersStream,
    this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title ?? context.l10n.groupMembersTitle),
        StreamBuilder<List<GroupMemberProgressData>>(
          stream: membersStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(context.l10n.groupMembersLoadFailed);
            }
            return SnapshotSkeleton<List<GroupMemberProgressData>>(
              snapshot: snapshot,
              skeleton: const ListRowsSkeleton(),
              builder: (context, members) {
                if (members.isEmpty) {
                  return Text(context.l10n.groupMembersListNoMembers);
                }
                return Column(
                  children: members
                      .map(
                        (member) => GroupMemberProgress(
                          name: member.name,
                          completion: member.completion,
                        ),
                      )
                      .toList(),
                );
              },
            );
          },
        ),
      ],
    );
  }
}
