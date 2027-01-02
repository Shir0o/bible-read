import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';

import '../pages/settings_page.dart';
import '../services/google_sign_in_factory.dart';
import '../services/reading_status_service.dart';
import '../services/vibration_service.dart';
import '../theme/app_theme.dart';
import 'app_bottom_sheet.dart';

/// The sheet opened from the avatar: a profile row, then Settings.
/// Sign out lives in Settings.
class AppMenuSheet extends StatefulWidget {
  const AppMenuSheet({
    super.key,
    required this.vibrationService,
    required this.parentContext,
    this.auth,
    this.firestore,
    this.deleteMessagingToken,
    this.mainPageBuilder,
  });

  final VibrationService vibrationService;
  final BuildContext parentContext;
  final FirebaseAuth? auth;
  final FirebaseFirestore? firestore;
  final Future<void> Function()? deleteMessagingToken;
  final Widget Function(BuildContext)? mainPageBuilder;

  static Future<void> show({
    required BuildContext context,
    VibrationService? vibrationService,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    Future<void> Function()? deleteMessagingToken,
    Widget Function(BuildContext)? mainPageBuilder,
  }) {
    if (!context.mounted) {
      return Future.value();
    }

    return showAppSheet<void>(
      context: context,
      builder: (sheetContext) {
        return AppMenuSheet(
          vibrationService: vibrationService ?? const VibrationService(),
          parentContext: context,
          auth: auth,
          firestore: firestore,
          deleteMessagingToken: deleteMessagingToken,
          mainPageBuilder: mainPageBuilder,
        );
      },
    );
  }

  /// Opens Settings directly, as the web's account button does.
  static Future<void> openSettings(
    BuildContext context, {
    required VibrationService vibrationService,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    Future<void> Function()? deleteMessagingToken,
    Widget Function(BuildContext)? mainPageBuilder,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          auth: auth ?? FirebaseAuth.instance,
          firestore: firestore ?? FirebaseFirestore.instance,
          googleSignInProvider: createGoogleSignIn,
          vibrationService: vibrationService,
          deleteMessagingToken: deleteMessagingToken,
          mainPageBuilder: mainPageBuilder,
        ),
      ),
    );
  }

  @override
  State<AppMenuSheet> createState() => _AppMenuSheetState();
}

class _AppMenuSheetState extends State<AppMenuSheet> {
  /// Closes the sheet, then runs [action] against the page that opened it.
  void _closeThen(void Function(BuildContext context) action) {
    unawaited(widget.vibrationService.lightImpact());
    Navigator.of(context).pop();
    action(widget.parentContext);
  }

  void _openSettings(BuildContext context) {
    AppMenuSheet.openSettings(
      context,
      vibrationService: widget.vibrationService,
      auth: widget.auth,
      firestore: widget.firestore,
      deleteMessagingToken: widget.deleteMessagingToken,
      mainPageBuilder: widget.mainPageBuilder,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final auth = widget.auth;
    final firestore = widget.firestore;

    return SingleChildScrollView(
      key: const Key('menu_scroll_view'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gap20,
        AppSpacing.gap16,
        AppSpacing.gap20,
        AppSpacing.gap32,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProfileRow(auth: auth, firestore: firestore),
          Divider(height: AppSpacing.gap24, color: colorScheme.outlineVariant),
          _SheetRow(
            icon: Icons.settings_outlined,
            label: context.l10n.appMenuSettings,
            onTap: () => _closeThen(_openSettings),
          ),
        ],
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({this.auth, this.firestore});

  final FirebaseAuth? auth;
  final FirebaseFirestore? firestore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final user = auth?.currentUser;
    final rawName = (user?.displayName ?? '').trim();
    final name = rawName.isEmpty ? context.l10n.appMenuDefaultName : rawName;
    final photoUrl = user?.photoURL;

    Widget subtitle(String text) =>
        Text(text, style: theme.textTheme.bodySmall);

    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.primaryContainer,
            image: photoUrl != null
                ? DecorationImage(
                    image: CachedNetworkImageProvider(photoUrl),
                    fit: BoxFit.cover,
                  )
                : null,
          ),
          alignment: Alignment.center,
          child: photoUrl == null
              ? Text(
                  name[0].toUpperCase(),
                  style: theme.textTheme.titleMedium
                      ?.copyWith(color: colorScheme.primary),
                )
              : null,
        ),
        const SizedBox(width: AppSpacing.gap12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.gap2),
              if (user != null && firestore != null)
                StreamBuilder<int>(
                  stream: ReadingStatusService(firestore: firestore!)
                      .watchStreak(user.uid),
                  builder: (context, snapshot) {
                    final streak = snapshot.data ?? 0;
                    return subtitle(
                      streak > 0
                          ? context.l10n.appMenuStreak(streak)
                          : context.l10n.appMenuKeepShowingUp,
                    );
                  },
                )
              else
                subtitle(context.l10n.appMenuKeepShowingUp),
            ],
          ),
        ),
      ],
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.rInset),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.gap12,
          horizontal: AppSpacing.gap4,
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: colorScheme.onSurfaceVariant),
            const SizedBox(width: AppSpacing.gap12),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyLarge
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
