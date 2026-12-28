import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';

import '../services/vibration_service.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import 'app_top_bar.dart';
import 'common_styles.dart';
import 'navigation_menu_scope.dart';

/// An optional pill on the right of [AppHeader], e.g. Circle's "Invite".
class AppHeaderAction {
  const AppHeaderAction({
    required this.label,
    required this.onPressed,
    this.icon = Icons.add,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
}

/// The shared tab header (design C): a small dim eyebrow over a large serif
/// title on the left; on the right an optional [action] pill, then the avatar
/// that opens the menu sheet. The avatar carries the unread-notification count.
class AppHeader extends StatelessWidget {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final VibrationService vibrationService;
  final DateTime Function() dateProvider;
  final String eyebrow;
  final String title;
  final AppHeaderAction? action;

  /// Optional status indicator shown before the avatar (Today's sun mark).
  final Widget? status;

  /// Optional ambient sync status indicator shown beside the date eyebrow.
  final Widget? syncIndicator;

  /// Whether the header adds the page's side padding itself. False on web
  /// pages inside a [PageWidth], which already has it.
  final bool padded;

  const AppHeader({
    super.key,
    required this.auth,
    required this.firestore,
    required this.vibrationService,
    required this.dateProvider,
    required this.eyebrow,
    required this.title,
    this.action,
    this.status,
    this.syncIndicator,
    this.padded = true,
  });

  static const double _maxTitleScale = 1.15;
  static const double _maxEyebrowScale = 1.25;
  static const double _compactWidthBreakpoint = 340;
  static const double _compactTextScaleBreakpoint = 1.25;

  @override
  Widget build(BuildContext context) {
    final user = auth.currentUser;
    final colorScheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.textScalerOf(context).scale(1.0) >
        _compactTextScaleBreakpoint;

    return LayoutBuilder(
      builder: (context, constraints) {
        final useCompactLayout =
            compact || constraints.maxWidth < _compactWidthBreakpoint;
        return Container(
          constraints: BoxConstraints(minHeight: padded ? 80 : 0),
          padding: padded
              ? const EdgeInsets.fromLTRB(
                  AppSpacing.hPadding,
                  AppSpacing.gap8,
                  AppSpacing.hPadding,
                  AppSpacing.gap16,
                )
              : const EdgeInsets.only(bottom: AppSpacing.gap20),
          child: useCompactLayout
              ? _buildCompactContent(
                  context,
                  colorScheme: colorScheme,
                  user: user,
                )
              : _buildSingleRowContent(
                  context,
                  colorScheme: colorScheme,
                  user: user,
                ),
        );
      },
    );
  }

  Widget _buildSingleRowContent(
    BuildContext context, {
    required ColorScheme colorScheme,
    required User? user,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildEyebrow(context, colorScheme: colorScheme),
              const SizedBox(height: AppSpacing.gap4),
              // The title is already display-sized; past 1.15x it would
              // squeeze to an ellipsis beside the action pill.
              _buildTitle(context, colorScheme: colorScheme),
            ],
          ),
        ),
        _buildRightChrome(context, user: user),
      ],
    );
  }

  /// At narrow widths or large text scales the title cannot share a row with
  /// the right chrome without wrapping into empty space. Stack it full-width
  /// under a compact top row instead.
  Widget _buildCompactContent(
    BuildContext context, {
    required ColorScheme colorScheme,
    required User? user,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          key: const ValueKey('app_header_top_row'),
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: _maxEyebrowScale,
                child: _buildEyebrow(context, colorScheme: colorScheme),
              ),
            ),
            _buildRightChrome(context, user: user),
          ],
        ),
        const SizedBox(height: AppSpacing.gap4),
        _buildTitle(context, colorScheme: colorScheme),
      ],
    );
  }

  Widget _buildEyebrow(
    BuildContext context, {
    required ColorScheme colorScheme,
  }) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.gap8,
      children: [
        Text(
          eyebrow.toUpperCase(),
          key: const ValueKey('app_header_eyebrow'),
          style: AppTextStyles.caption(context).copyWith(
            color: colorScheme.onSurfaceVariant,
            fontSize: Breakpoints.web ? 12 : null,
            letterSpacing: Breakpoints.web ? 1.4 : null,
          ),
        ),
        if (syncIndicator != null) syncIndicator!,
      ],
    );
  }

  Widget _buildTitle(
    BuildContext context, {
    required ColorScheme colorScheme,
  }) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTitleScale,
      child: Text(
        title,
        key: const ValueKey('app_header_title'),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.topBarTitle(context).copyWith(
          color: colorScheme.onSurface,
          fontSize: !Breakpoints.web
              ? null
              : switch (Breakpoints.of(context)) {
                  ScreenSize.phone => 28,
                  ScreenSize.tablet => 34,
                  ScreenSize.laptop => 42,
                },
        ),
      ),
    );
  }

  Widget _buildRightChrome(BuildContext context, {required User? user}) {
    // The laptop top bar already holds the check-in and account buttons.
    final inTopBar = Breakpoints.isLaptop(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (action != null) ...[
          const SizedBox(width: AppSpacing.gap12),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: _maxTitleScale,
            child: _ActionPill(
              action: action!,
              vibrationService: vibrationService,
            ),
          ),
        ],
        if (!inTopBar) ...[
          if (status != null) ...[
            const SizedBox(width: AppSpacing.gap12),
            status!,
          ],
          if (Breakpoints.web)
            // The round button is 4px smaller than its target on each side;
            // moved out by that much, it ends on the page's edge.
            Transform.translate(
              offset: const Offset(AppSpacing.gap4, 0),
              child: TopBarAccountButton(
                user: user,
                onPressed: () {
                  vibrationService.lightImpact();
                  NavigationMenuScope.maybeOf(context)?.showMenu(context);
                },
              ),
            )
          else ...[
            const SizedBox(width: AppSpacing.gap12),
            _Avatar(user: user, vibrationService: vibrationService),
          ],
        ],
      ],
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({required this.action, required this.vibrationService});

  final AppHeaderAction action;
  final VibrationService vibrationService;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = AppColors.of(context);
    final web = Breakpoints.web;
    final ink = web ? colorScheme.primary : colorScheme.onPrimaryContainer;
    final line = BorderSide(color: appColors.primaryLine);
    return Material(
      color: web ? colorScheme.surfaceContainerLowest : appColors.primarySoft,
      shape: web
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.rButton),
              side: line,
            )
          : StadiumBorder(side: line),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          vibrationService.lightImpact();
          action.onPressed();
        },
        child: Container(
          constraints: BoxConstraints(minHeight: web ? 44 : 48),
          padding: EdgeInsets.symmetric(
            horizontal: web ? AppSpacing.gap16 : AppSpacing.gap12,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                action.icon,
                size: AppSpacing.iconMd,
                color: ink,
              ),
              const SizedBox(width: AppSpacing.gap4),
              Text(
                action.label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: ink,
                      fontWeight: web ? FontWeight.w600 : FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.user,
    required this.vibrationService,
  });

  final User? user;
  final VibrationService vibrationService;

  static const double _size = 48;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final name = (user?.displayName ?? '').trim();
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    final photoUrl = user?.photoURL;

    // The outer node owns the label, so TalkBack and VoiceOver announce one
    // clean "Open menu" button. The InkWell inside keeps its tap action and
    // focus flags, which merge into this node.
    return Semantics(
      container: true,
      button: true,
      label: context.l10n.appHeaderOpenMenu,
      child: Tooltip(
        message: context.l10n.appHeaderOpenMenu,
        excludeFromSemantics: true,
        child: SizedBox(
          width: _size,
          height: _size,
          child: Material(
            color: colorScheme.primaryContainer,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                vibrationService.lightImpact();
                NavigationMenuScope.maybeOf(context)?.showMenu(context);
              },
              child: ExcludeSemantics(
                child: photoUrl != null
                    ? Ink.image(
                        image: CachedNetworkImageProvider(photoUrl),
                        fit: BoxFit.cover,
                      )
                    : Center(
                        child: Text(
                          initial,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(color: colorScheme.primary),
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
