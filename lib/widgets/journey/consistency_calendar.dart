import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../l10n/l10n.dart';
import '../skeleton.dart';
import '../../theme/app_theme.dart';
import '../../theme/breakpoints.dart';
import '../../widgets/skeletons/consistency_calendar_skeleton.dart';
import '../skeleton_loader.dart';
import '../../services/reading_status_service.dart';

class ConsistencyCalendar extends StatefulWidget {
  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final bool showTitle;

  /// Drops the calendar's own card surface so it can sit inside another card.
  final bool embedded;
  final bool isLoading;
  final Set<DateTime>? initialReadDates;

  const ConsistencyCalendar({
    super.key,
    required this.firestore,
    required this.auth,
    this.showTitle = true,
    this.embedded = false,
    this.isLoading = false,
    this.initialReadDates,
  });

  @override
  State<ConsistencyCalendar> createState() => _ConsistencyCalendarState();
}

class _ConsistencyCalendarState extends State<ConsistencyCalendar> {
  DateTime _currentMonth = DateTime.now();
  Set<DateTime> _readDates = {};
  bool _loading = false;
  late final ReadingStatusService _readingStatusService;

  @override
  void initState() {
    super.initState();
    _readingStatusService = ReadingStatusService(
      firestore: widget.firestore,
      auth: widget.auth,
    );
    _currentMonth = DateTime(_currentMonth.year, _currentMonth.month, 1);

    if (widget.initialReadDates != null) {
      _readDates = widget.initialReadDates!;
    } else {
      _loadStats();
    }
  }

  void _changeMonth(int delta) {
    setState(() {
      _currentMonth = DateTime(
        _currentMonth.year,
        _currentMonth.month + delta,
        1,
      );
    });
    _loadStats();
  }

  Future<void> _loadStats() async {
    if (mounted) setState(() => _loading = true);
    final uid = widget.auth.currentUser?.uid;
    if (uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    try {
      final daysInMonth = DateTime(
        _currentMonth.year,
        _currentMonth.month + 1,
        0,
      ).day;

      final statusMap = await _readingStatusService.getReadStatusForRange(
        uid,
        daysInMonth,
        referenceDate: DateTime(
          _currentMonth.year,
          _currentMonth.month,
          daysInMonth,
        ),
      );

      final readDates = statusMap.entries
          .where((e) => e.value)
          .map((e) => DateTime.parse(e.key))
          .toSet();

      if (mounted) {
        setState(() {
          _readDates = readDates;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading stats: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  // Removed _queryRange as it's now in ReadingStatusService

  String? get _locale => Localizations.maybeLocaleOf(context)?.toString();

  /// One-letter weekday headers, Sunday first ("S M T W T F S" in English).
  List<String> get _weekdayLetters {
    final format = DateFormat('EEEEE', _locale);
    // January 1, 2023 was a Sunday.
    return [
      for (var i = 0; i < 7; i++) format.format(DateTime(2023, 1, 1 + i))
    ];
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final outerPadding = widget.embedded
        ? EdgeInsets.zero
        : const EdgeInsets.symmetric(horizontal: AppSpacing.hPadding);
    final isCurrentMonth =
        now.year == _currentMonth.year && now.month == _currentMonth.month;
    // The website's Path shows this month alone: no arrows and no legend.
    final compact = Breakpoints.web && widget.embedded;

    return Padding(
      padding: outerPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showTitle) ...[
            Text(
              context.l10n.consistencyCalendarTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.gap12),
          ],
          SkeletonLoader(
            loading: widget.isLoading,
            minTime: const Duration(milliseconds: 1000),
            skeleton: const ConsistencyCalendarSkeleton(),
            child: Container(
              decoration: widget.embedded
                  ? null
                  : BoxDecoration(
                      color: colorScheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(AppSpacing.rCard),
                      border: Border.all(color: AppColors.of(context).border),
                    ),
              padding: widget.embedded
                  ? EdgeInsets.zero
                  : const EdgeInsets.all(AppSpacing.gap20),
              child: Column(
                children: [
                  // Header
                  if (!compact) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            DateFormat.yMMMM(_locale).format(_currentMonth),
                            style: Theme.of(context).textTheme.titleMedium,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.chevron_left),
                              tooltip:
                                  context.l10n.consistencyCalendarPreviousMonth,
                              onPressed: () => _changeMonth(-1),
                            ),
                            const SizedBox(width: AppSpacing.gap8),
                            IconButton(
                              icon: const Icon(Icons.chevron_right),
                              tooltip:
                                  context.l10n.consistencyCalendarNextMonth,
                              onPressed:
                                  isCurrentMonth ? null : () => _changeMonth(1),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.gap16),
                  ],

                  _buildCalendarGrid(colorScheme),

                  if (!compact) ...[
                    const SizedBox(height: AppSpacing.gap16),

                    // Legend
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _buildLegendItem(
                          colorScheme,
                          label: context.l10n.consistencyCalendarMissed,
                          color: Colors.transparent,
                          // outlineVariant at half strength vanished on the
                          // dark card; match the legend label's tone instead.
                          borderColor: colorScheme.onSurfaceVariant.withValues(
                            alpha: 0.6,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.gap16),
                        _buildLegendItem(
                          colorScheme,
                          label: context.l10n.consistencyCalendarRead,
                          color: colorScheme.primary,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Screen-reader label for one day, e.g. "December 5, 2026, Read (Today)".
  String _dayLabel(DateTime date,
      {required bool isRead, required bool isToday}) {
    final l10n = context.l10n;
    final label = l10n.consistencyCalendarDayLabel(
      DateFormat.yMMMMd(_locale).format(date),
      isRead ? l10n.consistencyCalendarRead : l10n.consistencyCalendarMissed,
    );
    return isToday ? l10n.consistencyCalendarTodayLabel(label) : label;
  }

  Widget _buildLegendItem(
    ColorScheme colorScheme, {
    required String label,
    required Color color,
    Color? borderColor,
  }) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: borderColor != null ? Border.all(color: borderColor) : null,
          ),
        ),
        const SizedBox(width: AppSpacing.gap6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium,
        ),
      ],
    );
  }

  Widget _buildCalendarGrid(ColorScheme colorScheme) {
    if (_loading) {
      return Table(
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          // Header row
          TableRow(
            children: _weekdayLetters.map((day) {
              return SizedBox(
                width: 32,
                child: Center(
                  child: Text(
                    day,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              );
            }).toList(),
          ),
          const TableRow(
            children: [
              SizedBox(height: AppSpacing.gap8),
              SizedBox(height: AppSpacing.gap8),
              SizedBox(height: AppSpacing.gap8),
              SizedBox(height: AppSpacing.gap8),
              SizedBox(height: AppSpacing.gap8),
              SizedBox(height: AppSpacing.gap8),
              SizedBox(height: AppSpacing.gap8),
            ],
          ),
          // Skeleton rows
          for (int i = 0; i < 5; i++)
            TableRow(
              children: List.generate(7, (index) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.gap4),
                    child: Skeleton(width: 32, height: 32, radius: 16),
                  ),
                );
              }),
            ),
        ],
      );
    }

    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final daysInMonth = DateTime(
      _currentMonth.year,
      _currentMonth.month + 1,
      0,
    ).day;
    final weekdayOffset = firstDay.weekday % 7;

    // Previous month filler
    final prevMonthDays = DateTime(
      _currentMonth.year,
      _currentMonth.month,
      0,
    ).day;

    final cells = <Widget>[];
    // The website leaves the days of the months around this one blank, and
    // sets the days, which are not buttons, closer together.
    final web = Breakpoints.web;
    final dot = web ? 34.0 : 32.0;

    // Previous month days
    for (int i = 0; i < weekdayOffset; i++) {
      if (web) {
        cells.add(const SizedBox.shrink());
        continue;
      }
      final dayNum = prevMonthDays - weekdayOffset + i + 1;
      cells.add(
        SizedBox(
          width: 32,
          height: 32,
          child: Center(
            child: Text(
              '$dayNum',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                  ),
            ),
          ),
        ),
      );
    }

    // Current month days
    for (int i = 1; i <= daysInMonth; i++) {
      final date = DateTime(_currentMonth.year, _currentMonth.month, i);
      final isRead = _readDates.any((d) => _isSameDay(d, date));
      final isToday = _isSameDay(DateTime.now(), date);

      cells.add(
        Semantics(
          label: _dayLabel(date, isRead: isRead, isToday: isToday),
          excludeSemantics: true,
          child: Container(
            constraints:
                web ? null : const BoxConstraints(minHeight: 48, minWidth: 48),
            alignment: Alignment.center,
            child: Container(
              width: dot,
              height: dot,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isRead ? colorScheme.primary : Colors.transparent,
                border: isToday && !isRead
                    ? Border.all(
                        color: web
                            ? colorScheme.primary
                            : colorScheme.primary.withValues(alpha: 0.5),
                        width: web ? 2 : 1,
                      )
                    : null,
              ),
              child: Center(
                child: Text(
                  '$i',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: isRead
                            ? colorScheme.onPrimary
                            : (isToday
                                ? colorScheme.primary
                                : colorScheme.onSurface),
                        fontWeight: isRead || isToday
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Next month days (fill row)
    final remainingCells = 7 - (cells.length % 7);
    if (remainingCells < 7) {
      for (int i = 1; i <= remainingCells; i++) {
        if (web) {
          cells.add(const SizedBox.shrink());
          continue;
        }
        cells.add(
          SizedBox(
            width: 32,
            height: 32,
            child: Center(
              child: Text(
                '$i',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color:
                          colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                    ),
              ),
            ),
          ),
        );
      }
    }

    final rows = <TableRow>[];

    // Header Row
    rows.add(
      TableRow(
        children: _weekdayLetters.map((day) {
          return SizedBox(
            width: 32,
            child: Center(
              child: Text(
                day,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          );
        }).toList(),
      ),
    );

    // Spacer Row
    rows.add(
      const TableRow(
        children: [
          SizedBox(height: AppSpacing.gap8),
          SizedBox(height: AppSpacing.gap8),
          SizedBox(height: AppSpacing.gap8),
          SizedBox(height: AppSpacing.gap8),
          SizedBox(height: AppSpacing.gap8),
          SizedBox(height: AppSpacing.gap8),
          SizedBox(height: AppSpacing.gap8),
        ],
      ),
    );

    // Day Rows
    for (int i = 0; i < cells.length; i += 7) {
      final rowCells = cells.sublist(i, i + 7);
      rows.add(
        TableRow(
          children: rowCells.map((cell) {
            return Center(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  vertical: web ? AppSpacing.gap2 : AppSpacing.gap4,
                ),
                child: cell,
              ),
            );
          }).toList(),
        ),
      );
    }

    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: rows,
    );
  }
}
