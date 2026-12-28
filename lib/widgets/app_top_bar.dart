import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';

import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import 'focus_ring_ink_well.dart';
import 'nav_glyphs.dart';

/// The laptop layout's navigation: the app's mark on the left, the
/// destinations in the middle, [actions] on the right.
///
/// Takes the same [NavigationDestination] list as the rail and the bottom bar.
class AppTopBar extends StatelessWidget {
  const AppTopBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
    this.actions = const [],
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationDestination> destinations;
  final List<Widget> actions;

  static const double height = 76;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: colorScheme.surface,
      shape: Border(bottom: BorderSide(color: AppColors.of(context).border)),
      child: SafeArea(
        bottom: false,
        child: Center(
          heightFactor: 1,
          child: Container(
            height: height,
            constraints:
                const BoxConstraints(maxWidth: Breakpoints.maxPageWidth),
            // The account button's circle is 4px inside its target; this much
            // less padding puts it on the page's right edge.
            padding: const EdgeInsets.only(
              left: AppSpacing.gap40,
              right: AppSpacing.gap40 - AppSpacing.gap4,
            ),
            // The bar has a fixed height, so its text may only grow so far.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        BookGlyph(color: colorScheme.onSurface),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Bible Read',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge
                                ?.copyWith(fontSize: 21),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Semantics(
                    container: true,
                    explicitChildNodes: true,
                    label: context.l10n.shellNavigation,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppSpacing.gap6,
                      children: [
                        for (var i = 0; i < destinations.length; i++)
                          _TopBarDestination(
                            destination: destinations[i],
                            selected: i == selectedIndex,
                            onTap: () => onDestinationSelected(i),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: AppSpacing.gap8,
                      children: actions,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBarDestination extends StatelessWidget {
  const _TopBarDestination({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final NavigationDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final radius = BorderRadius.circular(AppSpacing.rButton);

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: Ink(
        decoration: BoxDecoration(
          color: selected ? AppColors.of(context).primarySoft : null,
          borderRadius: radius,
        ),
        child: FocusRingInkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.only(
              left: AppSpacing.gap16,
              right: AppSpacing.gap20,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.gap8,
              children: [
                SizedBox.square(
                  dimension: 22,
                  child: selected
                      ? (destination.selectedIcon ?? destination.icon)
                      : destination.icon,
                ),
                Text(
                  destination.label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: selected
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The reader's initial or photo in the top bar; opens account and settings.
class TopBarAccountButton extends StatelessWidget {
  const TopBarAccountButton({
    super.key,
    required this.user,
    required this.onPressed,
  });

  final User? user;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final name = (user?.displayName ?? '').trim();
    final photoUrl = user?.photoURL;

    return Semantics(
      container: true,
      button: true,
      label: context.l10n.shellAccount,
      child: Tooltip(
        message: context.l10n.shellAccount,
        excludeFromSemantics: true,
        child: FocusRingInkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppSpacing.rPill),
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: CircleAvatar(
                radius: 20,
                backgroundColor: Color.alphaBlend(
                  AppColors.of(context).primarySoft,
                  colorScheme.primaryContainer,
                ),
                foregroundImage: photoUrl == null
                    ? null
                    : CachedNetworkImageProvider(photoUrl),
                child: name.isEmpty
                    ? Icon(
                        Icons.person_outline,
                        size: AppSpacing.iconMd,
                        color: colorScheme.onPrimaryContainer,
                      )
                    : ExcludeSemantics(
                        child: Text(
                          name[0].toUpperCase(),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
