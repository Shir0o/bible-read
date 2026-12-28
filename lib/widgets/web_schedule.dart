// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/l10n.dart';
import '../services/catch_up_engine.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import 'focus_ring_ink_well.dart';
import 'plan_day_list.dart';
import 'schedule_screen_view.dart';
import 'web_page_parts.dart';

/// The website's schedule of a personal plan: a month at a time, beside the
/// plan's progress, the readings left behind and a way to any other month.
/// Marking works as in [ScheduleScreenView]: forward only.
class WebScheduleView extends StatefulWidget {
  const WebScheduleView({
    super.key,
    required this.status,
    required this.onToggle,
    required this.onMarkMonth,
    this.onAdjustPace,
  });

  final CatchUpStatus status;

  /// Called with a position in [CatchUpStatus.entries]; never for done ones.
  final ValueChanged<int> onToggle;
  final ValueChanged<DateTime> onMarkMonth;
  final VoidCallback? onAdjustPace;

  @override
  State<WebScheduleView> createState() => _WebScheduleViewState();
}

class _WebScheduleViewState extends State<WebScheduleView> {
  List<ScheduleEntry> get _entries => widget.status.entries;

  /// The month to open on: the one of the current reading.
  DateTime get _homeMonth =>
      _monthOf((widget.status.currentEntry ?? _entries.first).date);

  late DateTime _month = _entries.isEmpty ? DateTime.now() : _homeMonth;

  static DateTime _monthOf(DateTime date) => DateTime(date.year, date.month);

  bool _inMonth(ScheduleEntry entry, DateTime month) =>
      _monthOf(entry.date) == month;

  @override
  Widget build(BuildContext context) {
    if (_entries.isEmpty) {
      return Text(
        context.l10n.scheduleViewEmpty,
        style: Theme.of(context).textTheme.bodyLarge,
      );
    }
    final size = Breakpoints.of(context);
    final missed = _missed(widget.status);
    final summary = _buildSummary(context);
    final behind = missed.isEmpty
        ? null
        : WebBehindCard(status: widget.status, onToggle: widget.onToggle);

    return switch (size) {
      ScreenSize.laptop => WebColumns(
          sideWidth: 340,
          gap: AppSpacing.gap32,
          main: _buildMonth(context),
          side: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.gap16,
            children: [
              summary,
              if (behind != null) behind,
              _buildMonths(context),
            ],
          ),
        ),
      _ => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WebGrid(
              columns: size == ScreenSize.tablet && behind != null ? 2 : 1,
              children: [summary, if (behind != null) behind],
            ),
            const SizedBox(height: AppSpacing.gap24),
            _buildMonth(context),
          ],
        ),
    };
  }

  Widget _buildSummary(BuildContext context) {
    final locale = planDateLocale(context);
    return WebCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            schedulePaceText(context, _entries),
            style: webSerif(context, 21),
          ),
          const SizedBox(height: AppSpacing.gap12),
          WebPlanProgress(status: widget.status),
          const SizedBox(height: AppSpacing.gap12),
          Text(
            context.l10n.webScheduleDates(
              formatPlanDateShortWithYear(_entries.first.date, locale),
              formatPlanDateShortWithYear(_entries.last.date, locale),
            ),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (widget.onAdjustPace != null) ...[
            const SizedBox(height: AppSpacing.gap16),
            OutlinedButton(
              style: webButton(48),
              onPressed: widget.onAdjustPace,
              child: Text(context.l10n.planDetailAdjustPace),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMonth(BuildContext context) {
    final l10n = context.l10n;
    final locale = planDateLocale(context);
    final first = _monthOf(_entries.first.date);
    final last = _monthOf(_entries.last.date);
    final primary = Theme.of(context).colorScheme.primary;
    final now = DateTime.now();
    final markable = _entries.any(
      (e) => _inMonth(e, _month) && !e.completed && !e.date.isAfter(now),
    );
    final indexes = [
      for (final (i, entry) in _entries.indexed)
        if (_inMonth(entry, _month)) i,
    ];

    Widget arrow(IconData icon, String label, int step, bool enabled) =>
        IconButton(
          icon: Icon(icon),
          color: primary,
          tooltip: label,
          onPressed: enabled
              ? () => setState(
                    () => _month = DateTime(_month.year, _month.month + step),
                  )
              : null,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.gap12,
                children: [
                  Semantics(
                    header: true,
                    liveRegion: true,
                    child: Text(
                      _capitalized(formatPlanMonthYear(_month, locale)),
                      style: webSerif(context, 26),
                    ),
                  ),
                  if (_month != _homeMonth)
                    TextButton(
                      onPressed: () => setState(() => _month = _homeMonth),
                      child: Text(l10n.scheduleViewToday),
                    ),
                  if (markable)
                    TextButton(
                      onPressed: () => widget.onMarkMonth(_month),
                      child: Text(l10n.scheduleViewMarkMonth),
                    ),
                ],
              ),
            ),
            arrow(
              Icons.chevron_left,
              l10n.webScheduleEarlierMonth,
              -1,
              _month.isAfter(first),
            ),
            arrow(
              Icons.chevron_right,
              l10n.webScheduleLaterMonth,
              1,
              _month.isBefore(last),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gap12),
        LayoutBuilder(
          builder: (context, constraints) {
            // Monday to Friday, plus the weekend days the plan reads on.
            final weekdays = {
              1, 2, 3, 4, 5, //
              for (final entry in _entries) entry.date.weekday,
            }.toList()
              ..sort();
            final cell =
                (constraints.maxWidth + AppSpacing.gap8) / weekdays.length -
                    AppSpacing.gap8;
            final calendar = Breakpoints.of(context) == ScreenSize.laptop &&
                cell >= MediaQuery.textScalerOf(context).scale(100);
            return calendar
                ? _buildCalendar(context, indexes, weekdays, cell >= 120)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.gap6,
                    children: [
                      for (final i in indexes) _day(i, _DayShape.row),
                    ],
                  );
          },
        ),
      ],
    );
  }

  Widget _day(int index, _DayShape shape) => _WebDay(
        key: ValueKey('schedule-row-${_entries[index].index}'),
        entry: _entries[index],
        status: widget.status.statuses[index],
        shape: shape,
        onTap: () => widget.onToggle(index),
      );

  /// Weeks as rows, each cell under its weekday.
  Widget _buildCalendar(
    BuildContext context,
    List<int> indexes,
    List<int> weekdays,
    bool roomy,
  ) {
    final locale = planDateLocale(context);
    // Weeks by their Monday; UTC keeps every day 24 hours long.
    final weeks = <DateTime, Map<int, int>>{};
    for (final i in indexes) {
      final date = _entries[i].date;
      final monday =
          DateTime.utc(date.year, date.month, date.day - date.weekday + 1);
      weeks.putIfAbsent(monday, () => {})[date.weekday] = i;
    }
    const gap = SizedBox(width: AppSpacing.gap8);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.gap8,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (final (n, weekday) in weekdays.indexed) ...[
                if (n > 0) gap,
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: roomy ? AppSpacing.gap12 : AppSpacing.gap8,
                    ),
                    child: Text(
                      // January 1, 2024 was a Monday.
                      _capitalized(
                        DateFormat.EEEE(locale)
                            .format(DateTime(2024, 1, weekday)),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        for (final week in weeks.values)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (n, weekday) in weekdays.indexed) ...[
                  if (n > 0) gap,
                  Expanded(
                    child: switch (week[weekday]) {
                      final i? => _day(
                          i,
                          roomy ? _DayShape.cell : _DayShape.narrowCell,
                        ),
                      null => const SizedBox.shrink(),
                    },
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  /// Every month of the plan with how much of it is read; each opens itself.
  Widget _buildMonths(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final locale = planDateLocale(context);
    final months = <DateTime, ({int done, int total})>{};
    for (final entry in _entries) {
      final month = _monthOf(entry.date);
      final count = months[month] ?? (done: 0, total: 0);
      months[month] = (
        done: count.done + (entry.completed ? 1 : 0),
        total: count.total + 1,
      );
    }
    final radius = BorderRadius.circular(AppSpacing.rChip);

    return WebCard(
      padding: const EdgeInsets.all(AppSpacing.gap12),
      child: WebGrid(
        columns: 2,
        gap: AppSpacing.gap6,
        children: [
          for (final MapEntry(key: month, value: count) in months.entries)
            Semantics(
              button: true,
              selected: month == _month,
              label: '${formatPlanMonthYear(month, locale)}, '
                  '${context.l10n.scheduleViewProgress(count.done, count.total)}',
              excludeSemantics: true,
              onTap: () => setState(() => _month = month),
              child: Material(
                color: month == _month
                    ? colorScheme.primaryContainer
                    : Colors.transparent,
                borderRadius: radius,
                child: FocusRingInkWell(
                  onTap: () => setState(() => _month = month),
                  borderRadius: radius,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.gap8,
                      ),
                      child: Row(
                        spacing: AppSpacing.gap6,
                        children: [
                          SizedBox(
                            width: MediaQuery.textScalerOf(context).scale(30),
                            child: Text(
                              _capitalized(
                                DateFormat.MMM(locale)
                                    .format(month)
                                    .replaceAll('.', ''),
                              ),
                              maxLines: 1,
                              softWrap: false,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                          Expanded(
                            child: _Bar(count.done / count.total, height: 6),
                          ),
                          Text(
                            '${count.done}/${count.total}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The website's page of a Group's plan: today's reading, then every day of
/// the schedule, beside the plan's progress and the way into the Group.
class WebGroupScheduleView extends StatelessWidget {
  const WebGroupScheduleView({
    super.key,
    required this.status,
    required this.onToggle,
    required this.readOnly,
    required this.links,
    required this.streak,
    this.todayCard,
    this.onAdjustPace,
  });

  final CatchUpStatus status;
  final ValueChanged<int> onToggle;

  /// Whether the reader is not a member, so nothing can be marked.
  final bool readOnly;

  /// The rows that lead into the Group, or none.
  final List<Widget> links;

  /// The days the Group has read together.
  final Stream<int> streak;
  final Widget? todayCard;
  final VoidCallback? onAdjustPace;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final entries = status.entries;
    final size = Breakpoints.of(context);

    final schedule = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.scheduleViewFullSchedule,
            style: webSerif(context, 24),
          ),
        ),
        const SizedBox(height: AppSpacing.gap12),
        WebGrid(
          columns: switch (size) {
            ScreenSize.phone => 1,
            ScreenSize.tablet => 2,
            ScreenSize.laptop => 3,
          },
          gap: AppSpacing.gap8,
          children: [
            for (final (i, entry) in entries.indexed)
              _WebDay(
                key: ValueKey('schedule-row-${entry.index}'),
                entry: entry,
                status: status.statuses[i],
                shape: _DayShape.tile,
                onTap: readOnly ? null : () => onToggle(i),
              ),
          ],
        ),
      ],
    );
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.gap16,
      children: [
        _buildProgress(context),
        if (!readOnly && _missed(status).isNotEmpty)
          WebBehindCard(status: status, onToggle: onToggle),
        if (links.isNotEmpty)
          WebCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: links,
            ),
          ),
      ],
    );

    if (size == ScreenSize.laptop) {
      return WebColumns(
        sideWidth: 380,
        main: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.gap32,
          children: [if (todayCard != null) todayCard!, schedule],
        ),
        side: side,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.gap24,
      children: [if (todayCard != null) todayCard!, side, schedule],
    );
  }

  Widget _buildProgress(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return WebCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WebPlanProgress(status: status),
          const SizedBox(height: AppSpacing.gap12),
          Text(
            '${schedulePaceText(context, status.entries)}. '
            '${l10n.webPaceEnds(formatPlanDateShortWithYear(
              status.entries.last.date,
              planDateLocale(context),
            ))}',
            style: theme.textTheme.bodyLarge
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          StreamBuilder<int>(
            stream: streak,
            builder: (context, snapshot) => (snapshot.data ?? 0) > 0
                ? Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.gap4),
                    child: Text(
                      l10n.groupStreakDays(snapshot.data!),
                      style: theme.textTheme.bodyLarge,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          if (onAdjustPace != null) ...[
            const SizedBox(height: AppSpacing.gap16),
            OutlinedButton(
              style: webButton(48),
              onPressed: onAdjustPace,
              child: Text(l10n.planDetailAdjustPace),
            ),
          ],
        ],
      ),
    );
  }
}

String _capitalized(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

List<int> _missed(CatchUpStatus status) => [
      for (final (i, state) in status.statuses.indexed)
        if (state == ReadingStatus.missed) i,
    ];

/// "13 of 24 read", the share as a percentage, and a bar.
class WebPlanProgress extends StatelessWidget {
  const WebPlanProgress({super.key, required this.status});

  final CatchUpStatus status;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleSmall;
    final share = status.total == 0 ? 0.0 : status.doneCount / status.total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.l10n
                    .scheduleViewProgress(status.doneCount, status.total),
                style: style,
              ),
            ),
            Text(
              '${(share * 100).round()}%',
              style: style?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gap8),
        ExcludeSemantics(child: _Bar(share, height: 8)),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.value, {required this.height});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.rSmall),
        child: LinearProgressIndicator(
          value: value,
          minHeight: height,
          color: Theme.of(context).colorScheme.primary,
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        ),
      );
}

/// The readings left behind, each with its own "Mark read".
class WebBehindCard extends StatelessWidget {
  const WebBehindCard({
    super.key,
    required this.status,
    required this.onToggle,
  });

  final CatchUpStatus status;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final missed = _missed(status);
    final locale = planDateLocale(context);

    return WebCard(
      color: colorScheme.tertiaryContainer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.catchUpReadingsBehind(missed.length),
            style: webSerif(context, 21)
                .copyWith(color: colorScheme.onTertiaryContainer),
          ),
          const SizedBox(height: AppSpacing.gap4),
          Text(
            l10n.webScheduleBehindHint,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: colorScheme.onTertiaryContainer),
          ),
          for (final i in missed)
            Padding(
              key: ValueKey('catch-up-row-${status.entries[i].index}'),
              padding: const EdgeInsets.only(top: AppSpacing.gap8),
              child: Material(
                color: colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(AppSpacing.rChip),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gap12,
                    AppSpacing.gap6,
                    AppSpacing.gap2,
                    AppSpacing.gap6,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              webPassage(context, status.entries[i].readings),
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              formatPlanDate(status.entries[i].date, locale),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        style: const ButtonStyle(
                          padding: WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: AppSpacing.gap8),
                          ),
                          minimumSize: WidgetStatePropertyAll(Size(44, 44)),
                        ),
                        onPressed: () => onToggle(i),
                        child: Text(l10n.webScheduleMarkRead),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum _DayShape { cell, narrowCell, row, tile }

/// One reading day. Pressing an unread one marks it read.
class _WebDay extends StatelessWidget {
  const _WebDay({
    super.key,
    required this.entry,
    required this.status,
    required this.shape,
    required this.onTap,
  });

  final ScheduleEntry entry;
  final ReadingStatus status;
  final _DayShape shape;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final locale = planDateLocale(context);
    final done = status == ReadingStatus.done;
    final missed = status == ReadingStatus.missed;
    final current = status == ReadingStatus.current;
    final isToday = DateUtils.isSameDay(entry.date, DateTime.now());
    final radius = BorderRadius.circular(AppSpacing.rField);

    final dim = done ? colorScheme.onSurfaceVariant : colorScheme.onSurface;
    final accent = missed
        ? colorScheme.onTertiaryContainer
        : current
            ? colorScheme.onPrimaryContainer
            : colorScheme.onSurfaceVariant;
    final caption = missed
        ? l10n.webScheduleToRevisit
        : isToday
            ? (done ? l10n.webScheduleTodayRead : l10n.scheduleViewToday)
            : current
                ? l10n.scheduleViewCurrent
                : null;
    final passage = webPassage(context, entry.readings);
    final date = formatPlanDate(entry.date, locale);

    Text passageText(double size) => Text(
          webUnbroken(passage),
          style: webSerif(context, size).copyWith(color: dim),
        );
    final captionStyle = theme.textTheme.bodySmall
        ?.copyWith(fontWeight: FontWeight.w600, color: accent);
    final number = Text(
      '${entry.date.day}',
      style: webSerif(context, 22).copyWith(color: accent),
    );
    final ring = _Ring(status: status);

    final content = switch (shape) {
      _DayShape.cell || _DayShape.narrowCell => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 132),
          child: Padding(
            padding: EdgeInsets.all(
              shape == _DayShape.cell ? AppSpacing.gap12 : AppSpacing.gap8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [Expanded(child: number), ring]),
                const SizedBox(height: AppSpacing.gap8),
                passageText(shape == _DayShape.cell ? 17 : 15),
                if (caption != null) ...[
                  const SizedBox(height: AppSpacing.gap8),
                  Text(caption, style: captionStyle),
                ],
              ],
            ),
          ),
        ),
      _DayShape.row => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 68),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gap12,
              vertical: AppSpacing.gap8,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(44),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _capitalized(formatPlanWeekday(entry.date, locale)),
                        maxLines: 1,
                        style: captionStyle,
                      ),
                      number,
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.gap12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      passageText(
                        Breakpoints.of(context) == ScreenSize.phone ? 17 : 19,
                      ),
                      if (caption != null) Text(caption, style: captionStyle),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.gap12),
                ring,
              ],
            ),
          ),
        ),
      _DayShape.tile => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 62),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gap16,
              vertical: AppSpacing.gap8,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      passageText(18),
                      Text(
                        missed
                            ? '$date · ${l10n.webScheduleToRevisit}'
                            : isToday
                                ? l10n.webGroupTodayDate(date)
                                : date,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: missed ? accent : null,
                        ),
                      ),
                    ],
                  ),
                ),
                if (done || missed) ring,
              ],
            ),
          ),
        ),
    };

    final tap = done ? null : onTap;
    return Semantics(
      button: tap != null,
      checked: done,
      label: [date, passage, if (caption != null) caption].join(', '),
      onTapHint: tap == null ? null : l10n.webScheduleMarkRead,
      excludeSemantics: true,
      onTap: tap,
      child: Material(
        color: done
            ? Colors.transparent
            : missed
                ? colorScheme.tertiaryContainer
                : current
                    ? colorScheme.primaryContainer
                    : colorScheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: missed
              ? BorderSide.none
              : BorderSide(
                  color: current ? appColors.primaryLine : appColors.border,
                ),
        ),
        child: tap == null
            ? content
            : FocusRingInkWell(
                onTap: tap,
                borderRadius: radius,
                child: content,
              ),
      ),
    );
  }
}

/// A filled check once read, otherwise an open circle.
class _Ring extends StatelessWidget {
  const _Ring({required this.status});

  final ReadingStatus status;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final done = status == ReadingStatus.done;
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? colorScheme.primary : null,
        border: done
            ? null
            : Border.all(
                color: status == ReadingStatus.missed
                    ? colorScheme.tertiary
                    : colorScheme.outline,
              ),
      ),
      child: done
          ? Icon(Icons.check, size: 18, color: colorScheme.onPrimary)
          : null,
    );
  }
}
