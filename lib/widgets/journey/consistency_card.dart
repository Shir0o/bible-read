import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../l10n/l10n.dart';

import '../../theme/app_theme.dart';
import '../../theme/breakpoints.dart';
import '../skeleton_loader.dart';
import '../skeletons/consistency_card_skeleton.dart';
import 'consistency_calendar.dart';

/// The Path tab's Consistency section: the current streak and the days shown
/// up this month above the calendar.
class ConsistencyCard extends StatelessWidget {
  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final bool loading;
  final int streak;
  final Set<DateTime>? readDates;
  final DateTime now;

  /// Whether the month's calendar follows the figures.
  final bool showCalendar;

  const ConsistencyCard({
    super.key,
    required this.firestore,
    required this.auth,
    required this.loading,
    required this.streak,
    required this.readDates,
    required this.now,
    this.showCalendar = true,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final month = DateFormat.MMMM(
      Localizations.maybeLocaleOf(context)?.toString(),
    ).format(now);

    return SkeletonLoader(
      loading: loading,
      minTime: const Duration(milliseconds: 1000),
      skeleton: const ConsistencyCardSkeleton(),
      child: Padding(
        // On the web the page already sets the side padding.
        padding: Breakpoints.web ? EdgeInsets.zero : AppSpacing.horizontal,
        child: Container(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(AppSpacing.rCard),
            border: Border.all(color: AppColors.of(context).border),
          ),
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _Figure(
                      value: l10n.consistencyCardDays(streak),
                      label: l10n.consistencyCardCurrentStreak,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gap12),
                  Expanded(
                    child: _Figure(
                      value: l10n.consistencyCardDays(readDates?.length ?? 0),
                      label: l10n.consistencyCardShownUpIn(month),
                    ),
                  ),
                ],
              ),
              if (showCalendar) ...[
                const SizedBox(height: AppSpacing.gap16),
                ConsistencyCalendar(
                  firestore: firestore,
                  auth: auth,
                  initialReadDates: readDates,
                  showTitle: false,
                  embedded: true,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  final String value;
  final String label;

  const _Figure({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.gap4),
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
