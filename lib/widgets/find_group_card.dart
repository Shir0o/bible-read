import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/group.dart';
import '../theme/app_theme.dart';
import 'common_styles.dart';

/// A compact public-group row for the "Find a group" browse sheet.
///
/// Shows only what a non-member is allowed to see before approval: the Group
/// name, what it is reading, and its member count. Member names, photos, and
/// daily Progress are deliberately absent (ADR-0003); tapping the row opens
/// the Group preview for the request-to-join flow.
class FindGroupCard extends StatelessWidget {
  /// The public Group being browsed.
  final Group group;

  /// The non-member-safe reading summary.
  final String readingSummary;

  /// Opens the Group preview.
  final VoidCallback onTap;

  const FindGroupCard({
    super.key,
    required this.group,
    required this.readingSummary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final count = group.memberCount;
    final countLabel = context.l10n.communityMemberCount(count);

    return CommonStyles.buildTappableCard(
      context: context,
      margin: const EdgeInsets.only(bottom: AppSpacing.gap12),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.title(context),
                ),
                const SizedBox(height: AppSpacing.gap4),
                Text(
                  '$readingSummary / $countLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.gap12),
          Icon(
            Icons.chevron_right,
            color: colorScheme.onSurfaceVariant,
            size: 20,
          ),
        ],
      ),
    );
  }
}
