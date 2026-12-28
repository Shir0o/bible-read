import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Button variants of the website's Circle pages.
abstract final class WebButtons {
  static ButtonStyle filled(BuildContext context, {double height = 54}) =>
      FilledButton.styleFrom(
        minimumSize: Size(0, height),
        textStyle: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
      );

  static ButtonStyle outlined(BuildContext context, {double height = 48}) =>
      OutlinedButton.styleFrom(
        minimumSize: Size(44, height),
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
        side: BorderSide(color: AppColors.of(context).primaryLine),
      );

  /// A text button that is still a full target, padded only [horizontal]ly.
  static ButtonStyle link({double horizontal = 0}) => TextButton.styleFrom(
        padding: EdgeInsets.symmetric(horizontal: horizontal),
        minimumSize: const Size(44, 44),
        alignment: Alignment.centerLeft,
      );

  /// A small tinted button, for Nudge.
  static ButtonStyle soft(BuildContext context) => TextButton.styleFrom(
        backgroundColor: AppColors.of(context).primarySoft,
        minimumSize: const Size(44, 44),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.rChip),
        ),
      );

  /// An outlined button on the primary-coloured invite card.
  static ButtonStyle onPrimary(BuildContext context) {
    final color = Theme.of(context).colorScheme.onPrimary;
    return OutlinedButton.styleFrom(
      minimumSize: const Size(44, 54),
      foregroundColor: color,
      side: BorderSide(color: color.withValues(alpha: 0.6)),
    );
  }

  /// A button that shows a value and opens its picker, shaped like a field.
  static ButtonStyle field(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return OutlinedButton.styleFrom(
      minimumSize: const Size(124, 48),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap12),
      foregroundColor: colorScheme.onSurface,
      side: BorderSide(color: colorScheme.outline),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.rField),
      ),
      textStyle: Theme.of(context).textTheme.titleSmall?.copyWith(fontSize: 15),
    );
  }
}
