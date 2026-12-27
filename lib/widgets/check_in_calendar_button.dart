// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';

import '../theme/app_theme.dart';
import 'focus_ring_ink_well.dart';

/// Today's date as a small calendar page that opens the check-in. A gold
/// check covers the date once today is read.
class CheckInCalendarButton extends StatelessWidget {
  const CheckInCalendarButton({
    super.key,
    required this.date,
    required this.done,
    required this.onPressed,
  });

  final DateTime date;
  final bool done;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final ink = colorScheme.onSurface;
    final label =
        done ? context.l10n.sunMarkDoneLabel : context.l10n.sunMarkOpenLabel;

    return Semantics(
      container: true,
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: FocusRingInkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppSpacing.rChip),
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: Container(
                width: 34,
                height: 36,
                decoration: BoxDecoration(
                  color: done
                      ? appColors.sunDeep
                      : colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(AppSpacing.rSmall),
                  border: Border(
                    top: BorderSide(color: ink, width: 8),
                    left: BorderSide(color: ink, width: 2),
                    right: BorderSide(color: ink, width: 2),
                    bottom: BorderSide(color: ink, width: 2),
                  ),
                ),
                alignment: Alignment.center,
                child: done
                    ? Icon(
                        Icons.check_rounded,
                        size: AppSpacing.iconMd,
                        color: appColors.sunInk,
                      )
                    : ExcludeSemantics(
                        child: Text(
                          '${date.day}',
                          textScaler: TextScaler.noScaling,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: ink,
                            fontWeight: FontWeight.w700,
                            height: 1,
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
