import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../l10n/l10n.dart';
import '../../models/reading_rhythm.dart';
import '../../services/error_logger.dart';
import '../../services/reading_rhythm_service.dart';
import '../../services/reminder_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/breakpoints.dart';
import '../../theme/check_in_sky.dart';
import '../common_styles.dart';
import '../skeleton.dart';
import '../skeleton_loader.dart';
import '../sun_mark.dart';

/// The daily reminder as Settings keeps it on this device.
typedef DailyReminder = ({bool enabled, TimeOfDay time});

/// The Path tab's "Your rhythm" section: the reader's usual reading time, the
/// days a week they show up, and their best month. Only they see it.
class RhythmCard extends StatefulWidget {
  const RhythmCard({
    super.key,
    required this.title,
    required this.firestore,
    required this.auth,
    required this.loading,
    required this.readDates,
    required this.now,
    this.loadReminder = _loadDailyReminder,
    this.saveReminder = _saveDailyReminder,
  });

  /// The section's heading, dropped with the card if nothing could be loaded.
  final Widget title;
  final FirebaseFirestore firestore;
  final FirebaseAuth auth;

  /// Whether [readDates] is still on its way; the card waits for it.
  final bool loading;

  /// This month's days shown up. The card reloads when they change.
  final Set<DateTime>? readDates;
  final DateTime now;

  final Future<DailyReminder> Function() loadReminder;
  final Future<void> Function(DailyReminder reminder) saveReminder;

  static Future<DailyReminder> _loadDailyReminder() async {
    final settings = await ReminderService().loadSettings();
    return (
      enabled: settings['enabled'] as bool,
      time: settings['time'] as TimeOfDay,
    );
  }

  static Future<void> _saveDailyReminder(DailyReminder reminder) =>
      ReminderService().saveSettings(reminder.enabled, reminder.time);

  @override
  State<RhythmCard> createState() => _RhythmCardState();
}

class _RhythmCardState extends State<RhythmCard> {
  ReadingRhythm? _rhythm;
  bool _failed = false;

  /// Null on the website, which cannot schedule reminders.
  DailyReminder? _reminder;

  /// What the reminder was before it was changed here, for Undo.
  DailyReminder? _reminderBefore;

  @override
  void initState() {
    super.initState();
    if (!widget.loading) unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant RhythmCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading) return;
    if (oldWidget.loading ||
        !setEquals(oldWidget.readDates, widget.readDates)) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final uid = widget.auth.currentUser?.uid;
    if (uid == null) {
      _failed = true;
      return;
    }
    try {
      final rhythm = await ReadingRhythmService(firestore: widget.firestore)
          .load(uid, today: widget.now);
      DailyReminder? reminder;
      if (rhythm.usualMinute != null && !Breakpoints.web) {
        try {
          reminder = await widget.loadReminder();
        } catch (e, st) {
          // The card reads well without the reminder.
          ErrorLogger.log(e, st);
        }
      }
      if (!mounted) return;
      setState(() {
        _rhythm = rhythm;
        _reminder = reminder;
      });
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (mounted) setState(() => _failed = _rhythm == null);
    }
  }

  Future<void> _setReminder(DailyReminder next, {DailyReminder? before}) async {
    final (oldReminder, oldBefore) = (_reminder, _reminderBefore);
    setState(() {
      _reminder = next;
      _reminderBefore = before;
    });
    try {
      await widget.saveReminder(next);
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (!mounted) return;
      setState(() {
        _reminder = oldReminder;
        _reminderBefore = oldBefore;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.settingsUpdatePreferenceFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const SizedBox.shrink();
    final rhythm = _rhythm;
    return Column(
      key: const Key('path-rhythm'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.title,
        Padding(
          // On the web the page already sets the side padding.
          padding: Breakpoints.web ? EdgeInsets.zero : AppSpacing.horizontal,
          child: SkeletonLoader(
            loading: rhythm == null,
            skeleton: const Skeleton(
              width: double.infinity,
              height: 320,
              radius: AppSpacing.rCard,
            ),
            child: rhythm == null
                ? const SizedBox.shrink()
                : _buildCard(context, rhythm),
          ),
        ),
      ],
    );
  }

  Widget _buildCard(BuildContext context, ReadingRhythm rhythm) {
    final border = BorderSide(color: AppColors.of(context).border);
    final parts = rhythm.isNew
        ? [_buildNew(context, rhythm)]
        : [
            _buildTime(context, rhythm),
            if (rhythm.daysPerWeek > 0) _buildWeek(context, rhythm),
            if (rhythm.bestMonth != null) _buildBestMonth(context, rhythm),
          ];
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
        border: Border.fromBorderSide(border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, part) in parts.indexed)
            Container(
              padding: const EdgeInsets.all(AppSpacing.cardPadding),
              decoration:
                  i == 0 ? null : BoxDecoration(border: Border(top: border)),
              child: part,
            ),
        ],
      ),
    );
  }

  Widget _buildNew(BuildContext context, ReadingRhythm rhythm) {
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    return _Part(
      title: l10n.rhythmDaysIn(rhythm.daysShownUp),
      label: rhythm.daysShownUp == 0 ? null : l10n.rhythmDaysInLabel,
      children: [
        ExcludeSemantics(
          child: Wrap(
            spacing: AppSpacing.gap8,
            runSpacing: AppSpacing.gap8,
            children: [
              for (var i = 0; i < ReadingRhythm.minDays; i++)
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < rhythm.daysShownUp ? colorScheme.primary : null,
                    border: Border.all(
                      color: i < rhythm.daysShownUp
                          ? colorScheme.primary
                          : AppColors.of(context).primaryLine,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.gap12),
        Text(
          l10n.rhythmTimePending,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }

  Widget _buildTime(BuildContext context, ReadingRhythm rhythm) {
    final l10n = context.l10n;
    final usual = rhythm.usualMinute;
    if (usual != null) {
      return _Part(
        title: l10n.rhythmUsualTime(_clock(context, usual)),
        label: l10n.rhythmUsualTimeLabel,
        children: [
          _DayBand(minutes: [usual]),
          ..._buildReminder(context, rhythm),
        ],
      );
    }
    if (rhythm.timesVary) {
      return _Part(
        title: l10n.rhythmVaried,
        label: l10n.rhythmVariedLabel,
        children: [_DayBand(minutes: rhythm.minutes, small: true)],
      );
    }
    return Text(
      l10n.rhythmTimePending,
      style: Theme.of(context).textTheme.bodyMedium,
    );
  }

  List<Widget> _buildReminder(BuildContext context, ReadingRhythm rhythm) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final suggested = _time(rhythm.reminderMinute!);
    if (Breakpoints.web) {
      return [
        const SizedBox(height: AppSpacing.gap12),
        Text(
          l10n.rhythmReminderWeb(suggested.format(context)),
          style: theme.textTheme.bodyMedium,
        ),
      ];
    }

    final reminder = _reminder;
    if (reminder == null) return const [];
    final before = _reminderBefore;
    final at = reminder.time.format(context);
    final inTime = reminder.enabled &&
        rhythm.remindsInTime(reminder.time.hour * 60 + reminder.time.minute);
    return [
      const SizedBox(height: AppSpacing.gap12),
      Container(
        padding: const EdgeInsets.all(AppSpacing.gap16),
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(AppSpacing.rInset),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: before != null,
              child: Text(
                before != null
                    ? l10n.rhythmReminderNow(at)
                    : reminder.enabled
                        ? l10n.rhythmReminderAt(at)
                        : l10n.rhythmReminderOffer,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            if (before != null) ...[
              const SizedBox(height: AppSpacing.gap12),
              FilledButton(
                style: AppButtonStyles.ghost(context),
                onPressed: () => _setReminder(before),
                child: Text(l10n.burstUndoUndo),
              ),
            ] else if (!inTime) ...[
              const SizedBox(height: AppSpacing.gap12),
              FilledButton(
                onPressed: () => _setReminder(
                  (enabled: true, time: suggested),
                  before: reminder,
                ),
                child: Text(
                  reminder.enabled
                      ? l10n.rhythmReminderMove(suggested.format(context))
                      : l10n.rhythmReminderSet(suggested.format(context)),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _buildWeek(BuildContext context, ReadingRhythm rhythm) {
    final l10n = context.l10n;
    final locale = _locale(context);
    final since = rhythm.since;
    final steadiest = [
      for (final day in rhythm.steadiest) _weekday('EEEE', locale, day),
    ];
    return _Part(
      title: rhythm.everyDay
          ? l10n.rhythmEveryDay
          : rhythm.daysPerWeek == 7
              ? l10n.rhythmAlmostEveryDay
              : l10n.rhythmDaysAWeek(rhythm.daysPerWeek),
      label: since == null
          ? l10n.rhythmLastWeeks
          : l10n.rhythmSince(DateFormat.MMMMd(locale).format(since)),
      children: [
        Row(
          spacing: AppSpacing.gap8,
          children: [
            for (final (i, share) in rhythm.weekdays.indexed)
              Expanded(
                child: Semantics(
                  label: '${_weekday('EEEE', locale, i)}, '
                      '${(share * 100).round()}%',
                  excludeSemantics: true,
                  child: _DayBar(
                    share: share,
                    letter: _weekday('ccccc', locale, i),
                  ),
                ),
              ),
          ],
        ),
        if (steadiest.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.gap12),
          Text(
            steadiest.length == 1
                ? l10n.rhythmSteadiestDay(steadiest.first)
                : l10n.rhythmSteadiestDays(steadiest.first, steadiest.last),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ],
    );
  }

  Widget _buildBestMonth(BuildContext context, ReadingRhythm rhythm) {
    final l10n = context.l10n;
    final locale = _locale(context);
    final best = rhythm.bestMonth!;
    final month = best.year == widget.now.year
        ? DateFormat.MMMM(locale)
        : DateFormat.yMMMM(locale);
    return _Part(
      title: l10n.rhythmBestMonth(rhythm.bestMonthDays, month.format(best)),
      label: rhythm.bestIsThisMonth
          ? l10n.rhythmBestMonthSoFar
          : rhythm.thisMonthDays == 0
              ? l10n.rhythmBestMonthLabel
              : l10n.rhythmBestMonthWithCurrent(
                  toBeginningOfSentenceCase(
                    DateFormat.MMMM(locale).format(widget.now),
                  ),
                  rhythm.thisMonthDays,
                ),
    );
  }
}

String? _locale(BuildContext context) =>
    Localizations.maybeLocaleOf(context)?.toString();

/// The name of [weekday], Sunday as 0. January 1, 2023 was a Sunday.
String _weekday(String pattern, String? locale, int weekday) =>
    DateFormat(pattern, locale).format(DateTime(2023, 1, 1 + weekday));

TimeOfDay _time(int minute) =>
    TimeOfDay(hour: minute ~/ 60, minute: minute % 60);

String _clock(BuildContext context, int minute) =>
    _time(minute).format(context);

/// One finding: a serif line, a quiet label, then whatever shows it.
class _Part extends StatelessWidget {
  const _Part({required this.title, this.label, this.children = const []});

  final String title;
  final String? label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: textTheme.headlineSmall),
        if (label case final label?) ...[
          const SizedBox(height: AppSpacing.gap4),
          Text(label, style: textTheme.bodySmall),
        ],
        if (children.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.gap16),
          ...children,
        ],
      ],
    );
  }
}

/// A day from midnight to midnight as the check-in sky, with a sun at each of
/// [minutes].
class _DayBand extends StatelessWidget {
  const _DayBand({required this.minutes, this.small = false});

  final List<int> minutes;
  final bool small;

  static const double _height = 28;

  @override
  Widget build(BuildContext context) {
    final size = small ? AppSpacing.gap16 : _height;
    // Times in the same half hour would only cover each other.
    final spots = {
      for (final minute in minutes) small ? minute ~/ 30 * 30 : minute,
    };
    // The card's words say all of this.
    return ExcludeSemantics(
      child: Column(
        children: [
          Container(
            height: _height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.rPill),
              gradient: const LinearGradient(
                colors: CheckInSky.dayBand,
                stops: CheckInSky.dayBandStops,
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) => Stack(
                children: [
                  for (final minute in spots)
                    Positioned(
                      left: (constraints.maxWidth * minute / (24 * 60) -
                              size / 2)
                          .clamp(0.0, constraints.maxWidth - size),
                      top: (_height - size) / 2,
                      child: SunMark(
                        size: size,
                        done: false,
                        borderWidth: small ? 1.5 : 2,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.gap4),
          // Each label is centred under its quarter of the day.
          Row(
            children: [
              const Spacer(),
              for (final hour in [6, 12, 18])
                Expanded(
                  flex: 2,
                  child: Text(
                    _clock(context, hour * 60),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              const Spacer(),
            ],
          ),
        ],
      ),
    );
  }
}

/// How much of one weekday the reader showed up on, over its letter.
class _DayBar extends StatelessWidget {
  const _DayBar({required this.share, required this.letter});

  final double share;
  final String letter;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppSpacing.rSmall);
    return Column(
      children: [
        Container(
          height: 56,
          alignment: Alignment.bottomCenter,
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: radius,
          ),
          child: FractionallySizedBox(
            widthFactor: 1,
            heightFactor: share,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colorScheme.primary,
                borderRadius: radius,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.gap4),
        Text(letter, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}
