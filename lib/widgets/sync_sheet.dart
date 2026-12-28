import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';

import 'app_bottom_sheet.dart';
import 'common_styles.dart';
import 'today_web.dart';

/// The one-time choice that lets finishing a plan reading also count as
/// "showing up" for the day.
///
/// Coupling is one-directional: marking the bare daily habit never advances a
/// plan. This sheet is shown the first time a user finishes a plan reading.
///
/// Returns `true` if the user chose to link the two ("Yes, count it as showing
/// up"), `false` if they chose to keep them separate, and `null` if dismissed
/// (treated by callers the same as keeping them separate, but the choice is
/// still considered answered).
class SyncSheet extends StatelessWidget {
  const SyncSheet({super.key});

  /// Shows the sheet and resolves to the user's choice (see class docs).
  static Future<bool?> show(BuildContext context) {
    if (Breakpoints.web) {
      return showDialog<bool>(
        context: context,
        barrierColor: AppColors.of(context).scrim,
        builder: (context) => const _SyncDialog(),
      );
    }
    return showAppSheet<bool>(
      context: context,
      builder: (context) => const SyncSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.gap24, AppSpacing.gap16,
          AppSpacing.gap24, AppSpacing.gap24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppSpacing.rInset),
                ),
                child: Icon(
                  Icons.explore_outlined,
                  color: colorScheme.onPrimaryContainer,
                  size: AppSpacing.iconLg,
                ),
              ),
              const SizedBox(width: AppSpacing.gap12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.syncSheetTitle,
                      style: AppTextStyles.subtitle(context),
                    ),
                    const SizedBox(height: AppSpacing.gap2),
                    Text(
                      context.l10n.syncSheetSubtitle,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.gap16),
          Text(
            context.l10n.syncSheetBody,
            style: AppTextStyles.body(
              context,
            ).copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
          ),
          const SizedBox(height: AppSpacing.gap12),
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gap12, vertical: AppSpacing.gap12),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppSpacing.rChip),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.settings_outlined,
                  size: AppSpacing.iconSm,
                  color: colorScheme.outline,
                ),
                const SizedBox(width: AppSpacing.gap8),
                Expanded(
                  child: Text(
                    context.l10n.syncSheetSettingsHint,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.45,
                        ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.gap16),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.check, size: 18),
            label: Text(context.l10n.syncSheetConfirm),
          ),
          const SizedBox(height: AppSpacing.gap8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.l10n.syncSheetKeepSeparate),
          ),
        ],
      ),
    );
  }
}

/// The same question on the website: a dialog, resting on the bottom edge of
/// a phone.
class _SyncDialog extends StatelessWidget {
  const _SyncDialog();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final phone = Breakpoints.of(context) == ScreenSize.phone;
    const corner = Radius.circular(AppSpacing.rSheet);
    final dim = colorScheme.onSurfaceVariant;

    return Dialog(
      alignment: phone ? Alignment.bottomCenter : Alignment.center,
      insetPadding: phone ? EdgeInsets.zero : const EdgeInsets.all(20),
      constraints: BoxConstraints(
        minWidth: phone ? double.infinity : 0,
        maxWidth: phone ? double.infinity : 480,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: phone
            ? const BorderRadius.vertical(top: corner)
            : const BorderRadius.all(corner),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: phone
            ? const EdgeInsets.fromLTRB(20, 24, 20, 28)
            : const EdgeInsets.all(AppSpacing.gap32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.gap12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.gap4,
                    children: [
                      Text(
                        l10n.syncSheetTitle,
                        style: webSerifText(context, 26, height: 1.2),
                      ),
                      Text(
                        l10n.syncSheetSubtitle,
                        style: webText(context, 15, height: 1.5, color: dim),
                      ),
                    ],
                  ),
                ),
                // Its cross, not its 44px target, lines up with the text.
                Transform.translate(
                  offset: const Offset(10, -8),
                  child: IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip:
                        MaterialLocalizations.of(context).closeButtonTooltip,
                    constraints:
                        const BoxConstraints.tightFor(width: 44, height: 44),
                    icon: Icon(Icons.close_rounded, size: 22, color: dim),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(l10n.webSyncBody, style: webText(context, 16, height: 1.5)),
            const SizedBox(height: 22),
            WebButton(
              label: l10n.syncSheetConfirm,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: 10),
            WebButton(
              label: l10n.syncSheetKeepSeparate,
              onPressed: () => Navigator.of(context).pop(false),
              primary: false,
            ),
            const SizedBox(height: AppSpacing.gap16),
            Text(
              l10n.webSyncSettingsHint,
              style: webText(context, 14, height: 1.5, color: dim),
            ),
          ],
        ),
      ),
    );
  }
}
