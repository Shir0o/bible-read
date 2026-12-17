import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';

import '../theme/app_theme.dart';

/// Sub-screen header matching the design's `SubHeader`: a 40px back chevron on
/// the left, a serif title, and optional right-hand actions.
class SubHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final Widget? right;
  final bool showBack;

  const SubHeader({
    super.key,
    required this.title,
    this.onBack,
    this.right,
    this.showBack = true,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      // The back button grows to a 48dp target, so the leading and top padding
      // lose the same 4dp to keep the title's left edge and the header height.
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gap8, AppSpacing.gap8, AppSpacing.gap12, AppSpacing.gap8),
      child: Row(
        children: [
          if (showBack && onBack != null)
            SizedBox(
              width: 48,
              height: 48,
              child: IconButton(
                tooltip: context.l10n.subHeaderBackTooltip,
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.chevron_left,
                  size: 28,
                  color: colorScheme.onSurface,
                ),
                onPressed: onBack,
              ),
            ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          if (right != null) right!,
        ],
      ),
    );
  }
}
