import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';

import '../models/group_schedule.dart';
import '../services/reference_parser.dart';
import '../services/vibration_service.dart';
import '../theme/app_theme.dart';
import 'common_styles.dart';
import 'group_plan_keys.dart';
import 'stepper_control.dart';

const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const List<String> _monthsLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const List<String> _weekdays = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

/// The locale to format plan dates in, or null outside any [Localizations].
String? planDateLocale(BuildContext context) =>
    Localizations.maybeLocaleOf(context)?.toString();

/// English keeps the app's hand-built formats; other languages use their own
/// date patterns from `intl`.
bool _isEnglish(String? locale) => locale == null || locale.startsWith('en');

/// Formats a date the way the rest of the app reads dates: `Tue, Sep 1`.
String formatPlanDate(DateTime date, [String? locale]) => _isEnglish(locale)
    ? '${_weekdays[date.weekday - 1]}, ${_months[date.month - 1]} ${date.day}'
    : DateFormat.MMMEd(locale).format(date);

/// [formatPlanDate] with the year: `Tue, Sep 1, 2027`.
String formatPlanDateWithYear(DateTime date, [String? locale]) =>
    _isEnglish(locale)
        ? '${formatPlanDate(date)}, ${date.year}'
        : DateFormat.yMMMEd(locale).format(date);

/// Short form for summary tiles: `Sep 1`.
String formatPlanDateShort(DateTime date, [String? locale]) =>
    _isEnglish(locale)
        ? '${_months[date.month - 1]} ${date.day}'
        : DateFormat.MMMd(locale).format(date);

/// Short form with the year: `Sep 1, 2026`.
String formatPlanDateShortWithYear(DateTime date, [String? locale]) =>
    _isEnglish(locale)
        ? '${formatPlanDateShort(date)}, ${date.year}'
        : DateFormat.yMMMd(locale).format(date);

/// Abbreviated weekday: `Mon`.
String formatPlanWeekday(DateTime date, [String? locale]) => _isEnglish(locale)
    ? _weekdays[date.weekday - 1]
    : DateFormat.E(locale).format(date);

/// Month and year: `September 2026`.
String formatPlanMonthYear(DateTime date, [String? locale]) =>
    _isEnglish(locale)
        ? '${_monthsLong[date.month - 1]} ${date.year}'
        : DateFormat.yMMMM(locale).format(date);

/// Renders a day's chapters the way they are read aloud: consecutive chapters
/// of one book collapse to a range, and a day spanning two books names both.
///
/// `['Jeremiah 2', 'Jeremiah 3']` becomes `Jeremiah 2–3`, and
/// `['Jeremiah 52', 'Lamentations 1']` becomes `Jeremiah 52 · Lamentations 1`.
///
/// [bookName] turns a canonical book name into the one shown (for example
/// `context.bibleRef`); by default names are shown as stored.
String formatChapterRun(
  List<String> chapters, {
  String Function(String book)? bookName,
}) {
  final name = bookName ?? (String book) => book;
  if (chapters.isEmpty) return '';

  final runs = <({String book, int start, int end})>[];
  for (final reference in chapters) {
    final book = ReferenceParser.parseBook(reference);
    final chapter = int.tryParse(
        RegExp(r'(\d+)\s*$').firstMatch(reference)?.group(1) ?? '');
    if (book == null || chapter == null) {
      // Unparseable entries are shown verbatim rather than dropped.
      runs.add((book: reference, start: -1, end: -1));
      continue;
    }
    final last = runs.isEmpty ? null : runs.last;
    if (last != null && last.book == book && last.end == chapter - 1) {
      runs[runs.length - 1] = (book: book, start: last.start, end: chapter);
    } else {
      runs.add((book: book, start: chapter, end: chapter));
    }
  }

  return runs.map((r) {
    if (r.start < 0) return name(r.book);
    return r.start == r.end
        ? '${name(r.book)} ${r.start}'
        : '${name(r.book)} ${r.start}–${r.end}';
  }).join(' · ');
}

/// The days of a plan, each adjustable in place.
///
/// Stepping one day reflows every day after it, so the reading stays in order.
/// Shared by the create form (showing the first few days) and the full
/// adjust-days screen (showing all of them).
class PlanDayList extends StatelessWidget {
  final List<GroupSchedule> days;

  /// Day indices whose length the reader set by hand.
  final Set<int> overriddenDays;

  /// Called with a day index and the count it should hold.
  final void Function(int dayIndex, int count) onSetCount;

  /// Rows to render. Null shows every day.
  final int? maxRows;

  /// Shown under the rows — typically how many days are not listed.
  final Widget? footer;

  final VibrationService vibrationService;

  const PlanDayList({
    super.key,
    required this.days,
    required this.overriddenDays,
    required this.onSetCount,
    this.maxRows,
    this.footer,
    this.vibrationService = const VibrationService(),
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = AppColors.of(context);
    final shown = maxRows == null
        ? days.length
        : (maxRows! < days.length ? maxRows! : days.length);

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
        border: Border.all(color: appColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < shown; i++)
            _DayRow(
              index: i,
              day: days[i],
              edited: overriddenDays.contains(i),
              showDivider: i > 0,
              onSetCount: onSetCount,
              vibrationService: vibrationService,
            ),
          if (footer != null) footer!,
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  final int index;
  final GroupSchedule day;
  final bool edited;
  final bool showDivider;
  final void Function(int dayIndex, int count) onSetCount;
  final VibrationService vibrationService;

  const _DayRow({
    required this.index,
    required this.day,
    required this.edited,
    required this.showDivider,
    required this.onSetCount,
    required this.vibrationService,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final l10n = context.l10n;

    return Container(
      key: GroupPlanKeys.dayRow(index),
      decoration: showDivider
          ? BoxDecoration(
              border: Border(top: BorderSide(color: appColors.border)),
            )
          : null,
      padding: const EdgeInsets.fromLTRB(AppSpacing.gap16, AppSpacing.gap12,
          AppSpacing.gap12, AppSpacing.gap12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 7,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      l10n.planDayListDayLabel(index + 1),
                      style: AppTextStyles.eyebrow(context).copyWith(
                        color: colorScheme.outline,
                      ),
                    ),
                    Text(
                      formatPlanDate(day.date, planDateLocale(context)),
                      style: theme.textTheme.bodySmall,
                    ),
                    if (edited)
                      Container(
                        key: GroupPlanKeys.daySetTag(index),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.gap8,
                          vertical: AppSpacing.gap2,
                        ),
                        decoration: BoxDecoration(
                          color: appColors.accentSoft,
                          borderRadius: BorderRadius.circular(AppSpacing.rChip),
                        ),
                        child: Text(
                          l10n.planDayListSetTag,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onTertiaryContainer,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.gap4),
                Text(
                  formatChapterRun(day.chapters, bookName: context.bibleRef),
                  style: theme.textTheme.titleLarge?.copyWith(height: 1.3),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.gap12),
          StepperControl(
            value: day.chapters.length,
            size: StepperSize.compact,
            decrementKey: GroupPlanKeys.dayStepperDec(index),
            incrementKey: GroupPlanKeys.dayStepperInc(index),
            decrementLabel: l10n.planDayListFewerOnDay(index + 1),
            incrementLabel: l10n.planDayListMoreOnDay(index + 1),
            vibrationService: vibrationService,
            onChanged: (count) => onSetCount(index, count),
          ),
        ],
      ),
    );
  }
}
