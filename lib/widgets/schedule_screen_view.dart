import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';
import '../services/catch_up_engine.dart';
import '../theme/app_theme.dart';
import 'plan_day_list.dart';

/// Weekly when readings are spaced ~4+ days apart (matches the group
/// schedule's cadence heuristic), else daily.
bool _readsWeekly(List<ScheduleEntry> entries) {
  if (entries.length < 2) return false;
  final gaps = <int>[];
  for (var i = 1; i < entries.length; i++) {
    gaps.add(entries[i].date.difference(entries[i - 1].date).inDays.abs());
  }
  gaps.sort();
  return gaps[gaps.length ~/ 2] >= 4;
}

/// "1 reading each week" / "3 readings a day" — the prototype's `paceText`,
/// adapted to count readings (each entry) rather than raw chapters.
String schedulePaceText(BuildContext context, List<ScheduleEntry> entries) {
  if (entries.isEmpty) return '';
  // Typical readings-per-session: chapters in the first non-empty entry.
  var per = 1;
  for (final e in entries) {
    if (e.readings.isNotEmpty) {
      per = e.readings.length;
      break;
    }
  }
  final l10n = context.l10n;
  return _readsWeekly(entries)
      ? l10n.scheduleViewPaceWeekly(per)
      : l10n.scheduleViewPaceDaily(per);
}

/// Faithful port of the design prototype's `ScheduleScreen` body
/// (`schedule.jsx`), used by `PlanDetailPage` for both group and personal plans.
///
/// Renders, top to bottom: a summary card (name + pace + progress meter + date
/// range + a "Jump to current" chip shown only when caught up), an optional
/// group "with your group" anchor, a gentle catch-up affordance (a tray for
/// groups, a quiet inline note for personal plans), an "in step" confirmation
/// (groups), and the full by-date schedule with dot-style status toggles and
/// month dividers.
///
/// Completion is forward-only: a [ReadingStatus.done] row is non-interactive
/// (no un-mark/undo), matching the design's final behavior (chat18). Everything
/// is driven by a [CatchUpStatus] from [CatchUpEngine], so it is cadence-
/// agnostic and identical for personal and shared plans.
class ScheduleScreenView extends StatefulWidget {
  /// Computed schedule + per-entry status from [CatchUpEngine].
  final CatchUpStatus status;

  /// Heading shown in the summary card eyebrow (plan title / group name).
  final String title;

  /// Whether this is a Shared plan — switches the catch-up affordance to the
  /// gentle tray, enables the "with your group" anchor and "in step" card, and
  /// adds the "· WITH GROUP" row caption.
  final bool isGroup;

  /// Invoked when a non-done row's toggle is tapped. [index] is the position in
  /// [CatchUpStatus.entries]. Never called for done rows (forward-only).
  final void Function(int index) onToggle;

  /// Invoked when a month header's "Mark month" action is tapped. [month] is
  /// the first day of the month; the host decides which entries to mark (up to
  /// and including today, per ADR-0005). Null hides the action (group
  /// surfaces keep day-by-day marking).
  final void Function(DateTime month)? onMarkMonth;

  /// Builds the group "with your group" anchor card for the current reading.
  /// Only used when [isGroup] and the current reading is due-and-unread. The
  /// host supplies it because member presence requires group streams.
  final WidgetBuilder? todayAnchorBuilder;

  /// When true, every toggle is non-interactive (e.g. a non-member viewing a
  /// group's schedule).
  final bool readOnly;

  /// Optional leading widget (e.g. a plan description) rendered above the
  /// summary card.
  /// Optional date representing "today" (defaults to DateTime.now() if null).
  final DateTime? today;

  final Widget? header;

  const ScheduleScreenView({
    super.key,
    required this.status,
    required this.title,
    required this.isGroup,
    required this.onToggle,
    this.onMarkMonth,
    this.todayAnchorBuilder,
    this.readOnly = false,
    this.header,
    this.today,
  });

  @override
  State<ScheduleScreenView> createState() => _ScheduleScreenViewState();
}

class _ScheduleScreenViewState extends State<ScheduleScreenView> {
  final ScrollController _controller = ScrollController();
  final GlobalKey _scheduleHeaderKey = GlobalKey();

  /// Per-row resume scroll keys, cached by row position so a row's key never
  /// moves to a different row — a moving GlobalKey would drag its element,
  /// and any active press state, onto another row.
  final Map<int, GlobalKey> _resumeKeys = {};
  GlobalKey _resumeKeyFor(int index) =>
      _resumeKeys.putIfAbsent(index, GlobalKey.new);

  bool _hasScrolled = false;
  bool _showScrollToTop = false;

  /// Entry most recently toggled, kept highlighted briefly so the reader sees
  /// completion land on the row they tapped (issue #777).
  int? _recentlyToggled;
  Timer? _feedbackTimer;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_scrollToResume(initial: true));
    });
  }

  void _onScroll() {
    final shouldShow = _controller.hasClients && _controller.offset > 300;
    if (shouldShow != _showScrollToTop) {
      setState(() => _showScrollToTop = shouldShow);
    }
  }

  void _scrollToTop() {
    if (_controller.hasClients) {
      _controller.animateTo(
        0,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onScroll);
    _feedbackTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  /// How long a freshly marked reading keeps the active highlight before
  /// settling into its completed look.
  static const _transientFeedbackDuration = Duration(milliseconds: 600);

  /// Preserves the visual scroll position of the schedule across layouts where
  /// elements above the schedule (such as the catch-up tray or in-step card)
  /// expand or collapse.
  void _preserveScrollAnchor(VoidCallback action) {
    double? headerYBefore;
    final headerBox =
        _scheduleHeaderKey.currentContext?.findRenderObject() as RenderBox?;
    if (headerBox != null && headerBox.attached) {
      headerYBefore = headerBox.localToGlobal(Offset.zero).dy;
    }

    action();

    if (headerYBefore != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_controller.hasClients) return;
        final currentHeaderBox =
            _scheduleHeaderKey.currentContext?.findRenderObject() as RenderBox?;
        if (currentHeaderBox != null && currentHeaderBox.attached) {
          final headerYAfter = currentHeaderBox.localToGlobal(Offset.zero).dy;
          final diff = headerYAfter - headerYBefore!;
          if (diff.abs() > 0.5) {
            final targetOffset = (_controller.offset + diff).clamp(
              _controller.position.minScrollExtent,
              _controller.position.maxScrollExtent,
            );
            _controller.jumpTo(targetOffset);
          }
        }
      });
    }
  }

  /// Handles a tap on entry [index]: flags the row for the transient
  /// highlight, forwards to the host's optimistic toggle, and schedules the
  /// highlight to settle without blocking on the backend.
  void _handleToggle(int index) {
    _preserveScrollAnchor(() {
      setState(() => _recentlyToggled = index);
      widget.onToggle(index);
    });
    _feedbackTimer?.cancel();
    _feedbackTimer = Timer(_transientFeedbackDuration, () {
      if (mounted) setState(() => _recentlyToggled = null);
    });
  }

  // ---- formatting helpers (ported from schedule.jsx) ----

  String? get _locale => planDateLocale(context);
  String _monthDay(DateTime d) => formatPlanDateShort(d, _locale);
  String _weekday(DateTime d) => formatPlanWeekday(d, _locale);
  String _fmtDate(DateTime d) => formatPlanDateShortWithYear(d, _locale);

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _isWeekly() => _readsWeekly(widget.status.entries);

  DateTime get _effectiveToday => widget.today ?? DateTime.now();

  /// Whether the current reading falls on today.
  bool _currentIsToday() {
    final cur = widget.status.currentEntry;
    return cur != null && _sameDay(cur.date, _effectiveToday);
  }

  /// Cadence-aware label for the current reading row.
  String _currentLabel() {
    final l10n = context.l10n;
    if (_currentIsToday()) return l10n.scheduleViewToday;
    return _isWeekly() ? l10n.scheduleViewThisWeek : l10n.scheduleViewCurrent;
  }

  /// Label for the summary card's jump button.
  String _jumpLabel() {
    final l10n = context.l10n;
    if (_currentIsToday()) return l10n.scheduleViewJumpToToday;
    return l10n.scheduleViewJumpToCurrent;
  }

  Future<void> _scrollToCurrent() async {
    final curIndex = widget.status.currentIndex;
    if (curIndex < 0) return;
    final ctx = _resumeKeys[curIndex]?.currentContext;
    if (ctx == null || !ctx.mounted) return;
    Scrollable.ensureVisible(ctx, alignment: 0.3);
    await Future.delayed(const Duration(milliseconds: 100));
    final after = _resumeKeys[curIndex]?.currentContext;
    if (after != null && after.mounted) {
      await Scrollable.ensureVisible(
        after,
        alignment: 0.1,
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _scrollToResume({bool initial = false}) async {
    if (initial && _hasScrolled) return;
    final ctx = _resumeKeys[widget.status.resumeIndex]?.currentContext;
    if (ctx == null || !ctx.mounted) return;
    _hasScrolled = true;
    Scrollable.ensureVisible(ctx, alignment: 0.3);
    await Future.delayed(const Duration(milliseconds: 100));
    final after = _resumeKeys[widget.status.resumeIndex]?.currentContext;
    if (after != null && after.mounted) {
      await Scrollable.ensureVisible(
        after,
        alignment: 0.1,
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final entries = status.entries;

    // Whether the current reading is due-and-unread (drives the group anchor).
    final showAnchor = widget.isGroup &&
        widget.todayAnchorBuilder != null &&
        status.currentIndex >= 0 &&
        status.statuses[status.currentIndex] == ReadingStatus.current;

    final missedItems = <int>[
      for (var i = 0; i < entries.length; i++)
        if (status.statuses[i] == ReadingStatus.missed) i,
    ];

    return Stack(
      children: [
        SingleChildScrollView(
          controller: _controller,
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.gap16, AppSpacing.gap4, AppSpacing.gap16, 80),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.header != null) ...[
                widget.header!,
                const SizedBox(height: AppSpacing.gap8),
              ],
              _buildSummaryCard(context),
              if (showAnchor) ...[
                const SizedBox(height: AppSpacing.gap16),
                widget.todayAnchorBuilder!(context),
              ],
              if (missedItems.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.gap16),
                widget.isGroup
                    ? _buildCatchUpTray(context, missedItems)
                    : _buildCatchUpNote(context, missedItems.length),
              ],
              if (widget.isGroup && status.inStep && status.doneCount > 0) ...[
                const SizedBox(height: AppSpacing.gap16),
                _buildInStepCard(context),
              ],
              const SizedBox(height: AppSpacing.gap20),
              KeyedSubtree(
                key: _scheduleHeaderKey,
                child: _buildFullScheduleHeader(context),
              ),
              const SizedBox(height: AppSpacing.gap4),
              if (entries.isEmpty)
                _buildEmpty(context)
              else
                ..._buildScheduleRows(context),
            ],
          ),
        ),
        Positioned(
          right: AppSpacing.gap16,
          bottom: AppSpacing.gap16,
          child: AnimatedScale(
            scale: _showScrollToTop ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            child: AnimatedOpacity(
              opacity: _showScrollToTop ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 200),
              child: FloatingActionButton.small(
                key: const Key('schedule_scroll_to_top_fab'),
                heroTag: 'schedule_scroll_to_top_fab',
                onPressed: _showScrollToTop ? _scrollToTop : null,
                tooltip: context.l10n.scheduleViewScrollToTop,
                child: const Icon(Icons.arrow_upward),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---- summary card ----

  Widget _buildSummaryCard(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final status = widget.status;
    final entries = status.entries;
    final total = entries.length;
    final pct = total > 0 ? status.doneCount / total : 0.0;

    // "Jump to today/current" whenever a current reading exists.
    final showJump = status.currentIndex >= 0;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: _cardDecoration(colorScheme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.title.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.gap6),
          Text(
            schedulePaceText(context, entries),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.gap12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.rSmall),
                  child: LinearProgressIndicator(
                    value: pct.clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      colorScheme.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.gap8),
              Text(
                context.l10n.scheduleViewProgress(status.doneCount, total),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (total > 0) ...[
            const SizedBox(height: AppSpacing.gap12),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.gap12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    '${_fmtDate(entries.first.date)} – '
                    '${_fmtDate(entries.last.date)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.outline,
                    ),
                  ),
                ),
                if (showJump)
                  _Chip(
                    icon: Icons.calendar_today_outlined,
                    label: _jumpLabel(),
                    onTap: () => unawaited(_scrollToCurrent()),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ---- catch-up affordances ----

  Widget _buildCatchUpTray(BuildContext context, List<int> missedItems) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: _cardDecoration(colorScheme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colorScheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(AppSpacing.rChip),
                ),
                child: Icon(
                  Icons.eco_outlined,
                  size: 20,
                  color: colorScheme.onTertiaryContainer,
                ),
              ),
              const SizedBox(width: AppSpacing.gap12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.scheduleViewCatchUpTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.gap2),
                    Text(
                      context.l10n.scheduleViewCatchUpBody,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.gap12),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.gap4),
          for (final i in missedItems) _buildCatchUpRow(context, i),
        ],
      ),
    );
  }

  Widget _buildCatchUpRow(BuildContext context, int i) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final entry = widget.status.entries[i];

    return Padding(
      key: ValueKey('catch-up-row-${entry.index}'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.gap12),
      child: Row(
        children: [
          SizedBox(
            width: 42,
            child: Column(
              children: [
                Text(
                  _weekday(entry.date).toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.tertiary,
                    letterSpacing: 1,
                  ),
                ),
                Text(
                  '${entry.date.day}',
                  style: theme.textTheme.titleLarge,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.gap12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.readings.map(context.bibleRef).join(', '),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  _monthDay(entry.date),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.outline,
                  ),
                ),
              ],
            ),
          ),
          _StatusToggle(
            status: ReadingStatus.missed,
            onTap: widget.readOnly ? null : () => _handleToggle(i),
          ),
        ],
      ),
    );
  }

  Widget _buildCatchUpNote(BuildContext context, int missed) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.gap16),
      decoration: _cardDecoration(colorScheme),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(AppSpacing.rChip),
            ),
            child: Icon(
              Icons.eco_outlined,
              size: 18,
              color: colorScheme.onTertiaryContainer,
            ),
          ),
          const SizedBox(width: AppSpacing.gap12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.scheduleViewToRevisit(missed),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.gap2),
                Text(
                  context.l10n.scheduleViewCatchUpHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.gap8),
          _Chip(
            label: context.l10n.scheduleViewJump,
            onTap: () => unawaited(_scrollToResume()),
          ),
        ],
      ),
    );
  }

  Widget _buildInStepCard(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.gap16),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(AppSpacing.rInset),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle,
              size: AppSpacing.iconLg, color: colorScheme.primary),
          const SizedBox(width: AppSpacing.gap12),
          Expanded(
            child: Text(
              context.l10n.scheduleViewInStep,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---- full schedule list ----

  Widget _buildFullScheduleHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            context.l10n.scheduleViewFullSchedule,
            style: theme.textTheme.titleMedium,
          ),
          if (!widget.readOnly)
            Text(
              context.l10n.scheduleViewTapToMark,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.outline,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Center(
        child: Text(
          context.l10n.scheduleViewEmpty,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  }

  List<Widget> _buildScheduleRows(BuildContext context) {
    final status = widget.status;
    final entries = status.entries;
    final currentLabel = _currentLabel();
    final rows = <Widget>[];
    String? lastMonthKey;

    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final monthKey = '${entry.date.year}-${entry.date.month}';
      if (monthKey != lastMonthKey) {
        lastMonthKey = monthKey;
        rows.add(_buildMonthRule(context, entry.date));
      }
      rows.add(_buildScheduleRow(context, i, currentLabel));
    }
    return rows;
  }

  Widget _buildMonthRule(BuildContext context, DateTime date) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final onMarkMonth = widget.onMarkMonth;

    // The action is offered only when the month has at least one entry that
    // can still be marked: not done, and not in the future (ADR-0005 marks
    // up to and including today, never ahead).
    final today = DateTime.now();
    final markable = onMarkMonth != null &&
        widget.status.entries.any(
          (e) =>
              e.date.year == date.year &&
              e.date.month == date.month &&
              !e.completed &&
              !e.date.isAfter(today),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gap2, AppSpacing.gap16, AppSpacing.gap2, AppSpacing.gap12),
      child: Row(
        children: [
          Text(
            formatPlanMonthYear(date, _locale).toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.outline,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(width: AppSpacing.gap12),
          Expanded(child: Divider(color: colorScheme.outlineVariant)),
          if (markable) ...[
            const SizedBox(width: AppSpacing.gap8),
            InkWell(
              onTap: () => _preserveScrollAnchor(() => onMarkMonth(date)),
              borderRadius: BorderRadius.circular(AppSpacing.rSmall),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.gap8, vertical: AppSpacing.gap4),
                child: Text(
                  context.l10n.scheduleViewMarkMonth,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildScheduleRow(BuildContext context, int i, String currentLabel) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final entry = widget.status.entries[i];
    final st = widget.status.statuses[i];

    final isCurrent = st == ReadingStatus.current;
    final isMissed = st == ReadingStatus.missed;
    final isDone = st == ReadingStatus.done;

    // The tapped row briefly holds the active treatment while the optimistic
    // completion lands, so feedback stays anchored to what was tapped.
    final bool isHighlighted = isCurrent || i == _recentlyToggled;

    final Color dateColor = isCurrent
        ? colorScheme.primary
        : isMissed
            ? colorScheme.tertiary
            : isDone
                ? colorScheme.outline
                : colorScheme.onSurface;

    final bool isResume = i == widget.status.resumeIndex;

    String? caption;
    Color captionColor = colorScheme.onSurfaceVariant;
    if (isCurrent) {
      caption = widget.isGroup
          ? context.l10n
              .scheduleViewWithGroupCaption(currentLabel.toUpperCase())
          : currentLabel.toUpperCase();
      captionColor = colorScheme.primary;
    } else if (isMissed) {
      caption = context.l10n.scheduleViewToRevisitCaption;
      captionColor = colorScheme.tertiary;
    } else if (isDone) {
      caption = context.l10n.scheduleViewReadCaption;
      captionColor = colorScheme.outline;
    }

    // The whole row is the tap target (the dot is a decorative indicator), so
    // marking is forgiving. Done rows are non-interactive (forward-only).
    final interactive = !widget.readOnly && !isDone;

    final inner = Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gap12, AppSpacing.gap8, AppSpacing.gap8, AppSpacing.gap8),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Column(
              children: [
                Text(
                  _weekday(entry.date).toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: dateColor,
                    letterSpacing: 1,
                  ),
                ),
                Text(
                  '${entry.date.day}',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: dateColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.gap12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.readings.map(context.bibleRef).join(', '),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: isDone ? colorScheme.outline : colorScheme.onSurface,
                  ),
                ),
                if (caption != null) ...[
                  const SizedBox(height: AppSpacing.gap2),
                  Text(
                    caption,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: captionColor,
                      fontWeight: isDone ? FontWeight.w600 : FontWeight.w700,
                      letterSpacing: isDone ? 0 : 0.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.gap8),
          _StatusToggle(status: st),
        ],
      ),
    );

    return AnimatedContainer(
      key: ValueKey('schedule-row-${entry.index}'),
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.only(bottom: AppSpacing.gap4),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isHighlighted
            ? colorScheme.primaryContainer.withValues(alpha: 0.35)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppSpacing.rInset),
        border: Border.all(
          color: isHighlighted
              ? colorScheme.primary.withValues(alpha: 0.25)
              : Colors.transparent,
        ),
      ),
      child: InkWell(
        onTap: interactive ? () => _handleToggle(i) : null,
        child: KeyedSubtree(
          // The jump chips scroll to either the resume row (first missed) or
          // the current row, so both need a key to ensureVisible against.
          key: isResume || i == widget.status.currentIndex
              ? _resumeKeyFor(i)
              : null,
          child: inner,
        ),
      ),
    );
  }

  BoxDecoration _cardDecoration(ColorScheme colorScheme) => BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.rInset),
        border: Border.all(color: colorScheme.outlineVariant, width: 0.5),
      );
}

/// A single tappable status dot, ported from the design's `StatusToggle`.
///
///   • done     — filled primary circle with a check (non-interactive)
///   • current  — soft primary circle with a plus
///   • missed   — tertiary (gold) dashed-style ring with a plus
///   • upcoming — quiet outline ring
class _StatusToggle extends StatelessWidget {
  final ReadingStatus status;
  final VoidCallback? onTap;

  const _StatusToggle({required this.status, this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    const ring = 26.0;

    Widget inner;
    switch (status) {
      case ReadingStatus.done:
        inner = Container(
          width: ring,
          height: ring,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.primary,
          ),
          child: Icon(Icons.check,
              size: AppSpacing.iconSm, color: colorScheme.onPrimary),
        );
        break;
      case ReadingStatus.current:
        inner = Container(
          width: ring,
          height: ring,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.primaryContainer,
            border: Border.all(
              color: colorScheme.primary.withValues(alpha: 0.5),
            ),
          ),
          child: Icon(Icons.add, size: 16, color: colorScheme.primary),
        );
        break;
      case ReadingStatus.missed:
        inner = Container(
          width: ring,
          height: ring,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: colorScheme.tertiary, width: 2),
          ),
          child: Icon(Icons.add,
              size: AppSpacing.iconSm, color: colorScheme.tertiary),
        );
        break;
      case ReadingStatus.upcoming:
        inner = Center(
          child: Container(
            width: ring - 11,
            height: ring - 11,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: colorScheme.outline.withValues(alpha: 0.5),
                width: 1.5,
              ),
            ),
          ),
        );
        break;
    }

    if (onTap == null) {
      return SizedBox(width: ring, height: ring, child: inner);
    }
    return InkResponse(
      onTap: onTap,
      radius: ring,
      child: SizedBox(width: ring, height: ring, child: inner),
    );
  }
}

/// Small pill button matching the design's `.chip` (used for "Jump…").
class _Chip extends StatelessWidget {
  final IconData? icon;
  final String label;
  final VoidCallback onTap;

  const _Chip({required this.label, required this.onTap, this.icon});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Material(
      color: colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(AppSpacing.rPill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.rPill),
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gap12, vertical: AppSpacing.gap8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon,
                    size: AppSpacing.iconSm,
                    color: colorScheme.onSurfaceVariant),
                const SizedBox(width: AppSpacing.gap6),
              ],
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
