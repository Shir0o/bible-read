import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/group_schedule.dart';
import '../models/reading_plan.dart';
import '../models/reading_plan_progress.dart';
import '../services/catch_up_engine.dart';
import '../services/error_logger.dart';
import '../services/group_service.dart';
import '../services/plan_pace.dart';
import '../services/plan_pace_service.dart';
import '../services/vibration_service.dart';
import '../theme/app_theme.dart';
import '../widgets/plan_day_list.dart';
import '../widgets/rebuild_confirm_dialog.dart';
import '../widgets/schedule_preview.dart';
import '../widgets/sub_header.dart';

/// Which re-pacing the reader chose. The screen pops this; the opener owns
/// persistence — the screen writes nothing itself, matching AdjustDaysPage.
enum PaceOption { stretch, keepFinish, chaptersPerDay, beginAgain }

/// Result payload returned by [AdjustPacePage].
class AdjustPaceResult {
  final PaceOption option;
  final int? chaptersPerDay;
  const AdjustPaceResult(this.option, {this.chaptersPerDay});
}

/// One card per option: a short promise, the resulting finish date, and what
/// happens to what the reader has already done.
class _OptionCard extends StatelessWidget {
  final String title;
  final String description;
  final String preview;
  final bool selected;
  final VoidCallback onTap;
  final Widget? extra;

  const _OptionCard({
    required this.title,
    required this.description,
    required this.preview,
    required this.selected,
    required this.onTap,
    this.extra,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.gap12),
      decoration: BoxDecoration(
        color: selected
            ? appColors.primarySoft
            : colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
        border: Border.all(
          color: selected ? appColors.primaryLine : appColors.border,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.gap16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    size: 20,
                    color: selected
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.gap6),
              Text(
                description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.gap8),
              Text(
                preview,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (extra != null) ...[
                const SizedBox(height: AppSpacing.gap12),
                extra!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "Adjust pace" — the answer to "edit my plan" (#810, #790).
///
/// Three options, the same three Groups already answer with:
///  - Stretch: the finish moves out by the days behind; nothing is marked
///    missed.
///  - Keep the finish: the remaining readings spread across the days left.
///  - Begin again: day one becomes today; the Showing-up record stays.
///
/// Each card previews the finish date the choice produces before the reader
/// commits. On a Shared plan the screen says the change is theirs alone.
class AdjustPacePage extends StatefulWidget {
  /// The reader's current view of the schedule — for a Shared plan, the
  /// Group's schedule (the arithmetic runs on the same dated shape either
  /// way).
  final List<GroupSchedule> days;

  /// Date ids (`YYYY-MM-DD`) the reader has completed under this schedule.
  final Set<String> completedDateIds;

  /// The reader's own catch-up numbers, shown as-is on the cards.
  final int daysBehind;

  /// Whether this plan is Shared — a Group's schedule — rather than the
  /// reader's own.
  final bool shared;

  final DateTime today;
  final VibrationService vibrationService;

  const AdjustPacePage({
    super.key,
    required this.days,
    required this.completedDateIds,
    required this.daysBehind,
    required this.shared,
    required this.today,
    this.vibrationService = const VibrationService(),
  });

  @override
  State<AdjustPacePage> createState() => _AdjustPacePageState();
}

class _AdjustPacePageState extends State<AdjustPacePage> {
  PaceOption? _selected;
  int _chaptersPerDay = 2;
  bool _showingReview = false;

  @override
  void initState() {
    super.initState();
    if (widget.days.isNotEmpty) {
      final firstWithChapters = widget.days.firstWhere(
        (d) => d.chapters.isNotEmpty,
        orElse: () => widget.days.first,
      );
      if (firstWithChapters.chapters.isNotEmpty) {
        _chaptersPerDay = firstWithChapters.chapters.length.clamp(1, 12);
      }
    }
  }

  List<GroupSchedule> _computeAdjusted(PaceOption option) {
    final days = widget.days;
    switch (option) {
      case PaceOption.stretch:
        return PlanPace.stretch(
          days: days,
          completedDateIds: widget.completedDateIds,
          resumeDate: PlanPace.resumeDate(
            days,
            widget.completedDateIds,
            today: widget.today,
          ),
        );
      case PaceOption.keepFinish:
        return PlanPace.redistribute(
          days: days,
          completedDateIds: widget.completedDateIds,
          resumeDate: PlanPace.resumeDate(
            days,
            widget.completedDateIds,
            today: widget.today,
          ),
          finishDate: PlanPace.finishOf(days) ?? widget.today,
        );
      case PaceOption.chaptersPerDay:
        return PlanPace.byChaptersPerDay(
          days: days,
          completedDateIds: widget.completedDateIds,
          resumeDate: PlanPace.resumeDate(
            days,
            widget.completedDateIds,
            today: widget.today,
          ),
          chaptersPerDay: _chaptersPerDay,
        );
      case PaceOption.beginAgain:
        return PlanPace.beginAgain(
          days: days,
          startDate: PlanPace.resumeDate(
            days,
            widget.completedDateIds,
            today: widget.today,
          ),
        );
    }
  }

  DateTime? _previewFinish(PaceOption option) {
    return PlanPace.finishOf(_computeAdjusted(option));
  }

  String _previewLine(BuildContext context, PaceOption option) {
    final l10n = context.l10n;
    final finish = _previewFinish(option);
    final previous = PlanPace.finishOf(widget.days);
    final finishLine =
        finish != null && previous != null && finish.isAfter(previous)
            ? l10n.adjustPaceFinishMovesLater
            : l10n.adjustPaceFinishStays;
    final base = switch (option) {
      PaceOption.stretch || PaceOption.keepFinish => finishLine,
      PaceOption.chaptersPerDay => l10n.adjustPaceChaptersADay(_chaptersPerDay),
      PaceOption.beginAgain => l10n.adjustPaceDayOneToday,
    };
    return finish == null
        ? base
        : l10n.adjustPacePreviewWithEnd(
            base,
            formatPlanDate(finish, planDateLocale(context)),
          );
  }

  String _effectLine(BuildContext context, PaceOption option) {
    final l10n = context.l10n;
    final done = widget.completedDateIds.length;
    return switch (option) {
      PaceOption.stretch => l10n.adjustPaceEffectStretch,
      PaceOption.keepFinish => l10n.adjustPaceEffectKeepFinish(done),
      PaceOption.chaptersPerDay =>
        l10n.adjustPaceEffectChaptersPerDay(done, _chaptersPerDay),
      PaceOption.beginAgain => l10n.adjustPaceEffectBeginAgain,
    };
  }

  String _formatPace(BuildContext context, List<GroupSchedule> list) {
    if (list.isEmpty) return '—';
    final totalChapters =
        list.fold<int>(0, (total, d) => total + d.chapters.length);
    final avg = totalChapters / list.length;
    final formatted = avg == avg.roundToDouble()
        ? avg.toStringAsFixed(0)
        : avg.toStringAsFixed(1);
    return context.l10n.adjustPaceChPerDay(formatted);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_showingReview,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _showingReview) {
          setState(() => _showingReview = false);
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: SafeArea(
          child:
              _showingReview ? _buildReview(context) : _buildOptions(context),
        ),
      ),
    );
  }

  Widget _buildOptions(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);

    final l10n = context.l10n;
    final options = [
      (
        PaceOption.stretch,
        l10n.adjustPaceStretchTitle,
        l10n.adjustPaceStretchBody(widget.daysBehind),
      ),
      (
        PaceOption.keepFinish,
        l10n.adjustPaceKeepFinishTitle,
        l10n.adjustPaceKeepFinishBody,
      ),
      (
        PaceOption.chaptersPerDay,
        l10n.adjustPaceChaptersTitle,
        l10n.adjustPaceChaptersBody,
      ),
      (
        PaceOption.beginAgain,
        l10n.adjustPaceBeginAgainTitle,
        l10n.adjustPaceBeginAgainBody,
      ),
    ];

    return Column(
      children: [
        SubHeader(
          title: l10n.adjustPaceTitle,
          onBack: () => Navigator.pop(context),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.hPadding,
              AppSpacing.gap4,
              AppSpacing.hPadding,
              AppSpacing.gap20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.adjustPaceIntro(widget.daysBehind),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.gap12),
                for (final (option, title, description) in options) ...[
                  _OptionCard(
                    title: title,
                    description: description,
                    preview: _previewLine(context, option),
                    selected: _selected == option,
                    onTap: () {
                      unawaited(widget.vibrationService.lightImpact());
                      setState(() => _selected = option);
                    },
                    extra: option == PaceOption.chaptersPerDay &&
                            _selected == PaceOption.chaptersPerDay
                        ? _buildChaptersStepper(context)
                        : null,
                  ),
                  if (_selected == option)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.gap4, 0,
                          AppSpacing.gap4, AppSpacing.gap12),
                      child: Text(
                        _effectLine(context, option),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
                if (widget.shared)
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.gap12),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(AppSpacing.rField),
                      border: Border.all(color: appColors.border),
                    ),
                    child: Text(
                      l10n.adjustPaceSharedNote,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(top: BorderSide(color: appColors.border)),
          ),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.hPadding,
            AppSpacing.gap12,
            AppSpacing.hPadding,
            AppSpacing.gap20,
          ),
          child: FilledButton(
            onPressed: _selected == null
                ? null
                : () {
                    unawaited(widget.vibrationService.lightImpact());
                    setState(() => _showingReview = true);
                  },
            child: Text(l10n.adjustPacePreviewChanges),
          ),
        ),
      ],
    );
  }

  Widget _buildChaptersStepper(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gap8,
        vertical: AppSpacing.gap4,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.rField),
        border: Border.all(color: appColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            key: const Key('chapters_per_day_decrement'),
            icon: const Icon(Icons.remove, size: 20),
            tooltip: context.l10n.adjustPaceDecrease,
            onPressed: _chaptersPerDay > 1
                ? () {
                    unawaited(widget.vibrationService.lightImpact());
                    setState(() => _chaptersPerDay--);
                  }
                : null,
          ),
          Text(
            context.l10n.adjustPaceChaptersPerDayValue(_chaptersPerDay),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          IconButton(
            key: const Key('chapters_per_day_increment'),
            icon: const Icon(Icons.add, size: 20),
            tooltip: context.l10n.adjustPaceIncrease,
            onPressed: _chaptersPerDay < 12
                ? () {
                    unawaited(widget.vibrationService.lightImpact());
                    setState(() => _chaptersPerDay++);
                  }
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildReview(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);

    final l10n = context.l10n;
    final option = _selected!;
    final adjusted = _computeAdjusted(option);
    final completedForStatus = option == PaceOption.beginAgain
        ? const <String>{}
        : widget.completedDateIds;
    final status = CatchUpEngine.forGroupSchedule(
      adjusted,
      completedForStatus,
      today: widget.today,
    );

    return Column(
      children: [
        SubHeader(
          title: l10n.adjustPaceReviewTitle,
          onBack: () => setState(() => _showingReview = false),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.hPadding,
              AppSpacing.gap4,
              AppSpacing.hPadding,
              AppSpacing.gap20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Preserved readings badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.gap12,
                    vertical: AppSpacing.gap8,
                  ),
                  decoration: BoxDecoration(
                    color: appColors.primarySoft,
                    borderRadius: BorderRadius.circular(AppSpacing.rField),
                    border: Border.all(color: appColors.primaryLine),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 18,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: AppSpacing.gap8),
                      Expanded(
                        child: Text(
                          option == PaceOption.beginAgain
                              ? l10n.adjustPaceRecordKeptReset
                              : l10n.adjustPaceReadingsKept(
                                  widget.completedDateIds.length,
                                ),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.gap16),

                // Comparison card (Pace & Finish Date)
                _buildComparisonCard(context, adjusted),

                const SizedBox(height: AppSpacing.gap16),

                // Schedule Preview
                SchedulePreview(
                  status: status,
                  title: l10n.adjustPaceSchedulePreview,
                  windowSize: 5,
                ),
              ],
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(top: BorderSide(color: appColors.border)),
          ),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.hPadding,
            AppSpacing.gap12,
            AppSpacing.hPadding,
            AppSpacing.gap20,
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _showingReview = false),
                  child: Text(l10n.adjustPaceBack),
                ),
              ),
              const SizedBox(width: AppSpacing.gap12),
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    unawaited(widget.vibrationService.lightImpact());
                    Navigator.pop(
                      context,
                      AdjustPaceResult(
                        _selected!,
                        chaptersPerDay: _selected == PaceOption.chaptersPerDay
                            ? _chaptersPerDay
                            : null,
                      ),
                    );
                  },
                  child: Text(l10n.adjustPaceConfirm),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildComparisonCard(
    BuildContext context,
    List<GroupSchedule> adjusted,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);

    final prevFinish = PlanPace.finishOf(widget.days);
    final newFinish = PlanPace.finishOf(adjusted);

    final l10n = context.l10n;
    final dateLocale = planDateLocale(context);
    final prevPace = _formatPace(context, widget.days);
    final newPace = _selected == PaceOption.chaptersPerDay
        ? l10n.adjustPaceChPerDay('$_chaptersPerDay')
        : _formatPace(context, adjusted);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.gap16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
        border: Border.all(color: appColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.adjustPaceComparisonTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.gap12),
          Row(
            children: [
              Expanded(
                child: _buildMetricCol(
                  context,
                  label: l10n.adjustPacePreviousPace,
                  value: prevPace,
                ),
              ),
              const SizedBox(width: AppSpacing.gap12),
              Expanded(
                child: _buildMetricCol(
                  context,
                  label: l10n.adjustPaceNewPace,
                  value: newPace,
                  highlight: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.gap12),
          Divider(height: 1, color: appColors.border),
          const SizedBox(height: AppSpacing.gap12),
          Row(
            children: [
              Expanded(
                child: _buildMetricCol(
                  context,
                  label: l10n.adjustPacePreviousFinish,
                  value: prevFinish != null
                      ? formatPlanDate(prevFinish, dateLocale)
                      : '—',
                ),
              ),
              const SizedBox(width: AppSpacing.gap12),
              Expanded(
                child: _buildMetricCol(
                  context,
                  label: l10n.adjustPaceNewFinish,
                  value: newFinish != null
                      ? formatPlanDate(newFinish, dateLocale)
                      : '—',
                  highlight: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCol(
    BuildContext context, {
    required String label,
    required String value,
    bool highlight = false,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.gap4),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: highlight ? colorScheme.primary : colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

/// Runs the Adjust pace flow on a personal plan (#810): the options run
/// against the plan's dated schedule, and the chosen one is persisted in
/// place. Shared by Path's plan card and Home's Plan ended card. Returns
/// whether a pace was applied, so the caller can refresh.
Future<bool> adjustPersonalPace(
  BuildContext context, {
  required FirebaseFirestore firestore,
  required String uid,
  required ReadingPlan plan,
  required UserPlanProgress progress,
  required DateTime today,
  required VibrationService vibrationService,
}) async {
  vibrationService.lightImpact();
  final days = PlanPace.datedPersonalSchedule(plan, progress.startDate);
  final completed = PlanPace.personalCompletedDateIds(plan, progress);
  final behind = PlanPace.daysBehind(days, completed, today: today);
  final choice = await Navigator.of(context).push<AdjustPaceResult>(
    MaterialPageRoute(
      builder: (_) => AdjustPacePage(
        days: days,
        completedDateIds: completed,
        daysBehind: behind,
        shared: false,
        today: today,
        vibrationService: vibrationService,
      ),
    ),
  );
  if (choice == null || !context.mounted) return false;
  try {
    final paceService = PlanPaceService(firestore: firestore);
    switch (choice.option) {
      case PaceOption.stretch:
        await paceService.applyPersonalSchedule(
          uid: uid,
          plan: plan,
          startDate: progress.startDate,
          adjusted: PlanPace.stretch(
            days: days,
            completedDateIds: completed,
            resumeDate: PlanPace.resumeDate(days, completed, today: today),
          ),
        );
      case PaceOption.keepFinish:
        await paceService.applyPersonalSchedule(
          uid: uid,
          plan: plan,
          startDate: progress.startDate,
          adjusted: PlanPace.redistribute(
            days: days,
            completedDateIds: completed,
            resumeDate: PlanPace.resumeDate(days, completed, today: today),
            finishDate: PlanPace.finishOf(days) ?? today,
          ),
        );
      case PaceOption.chaptersPerDay:
        await paceService.applyPersonalSchedule(
          uid: uid,
          plan: plan,
          startDate: progress.startDate,
          adjusted: PlanPace.byChaptersPerDay(
            days: days,
            completedDateIds: completed,
            resumeDate: PlanPace.resumeDate(days, completed, today: today),
            chaptersPerDay: choice.chaptersPerDay ?? 2,
          ),
        );
      case PaceOption.beginAgain:
        await paceService.beginPersonalPlanAgain(
          uid: uid,
          plan: plan,
          startDate: PlanPace.resumeDate(days, completed, today: today),
          progress: progress,
        );
    }
    if (!context.mounted) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.adjustPaceAppliedPersonal(plan.title)),
      ),
    );
    return true;
  } catch (e, st) {
    ErrorLogger.log(e, st);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.adjustPaceFailed),
        ),
      );
    }
    return false;
  }
}

/// Owner action: adjusts the Group schedule for every member, once the owner
/// confirms.
Future<bool> adjustSharedPace(
  BuildContext context, {
  required FirebaseFirestore firestore,
  required String uid,
  required String groupId,
  GroupService? groupService,
  String? groupName,
  required List<GroupSchedule> schedule,
  required Set<String> completedDateIds,
  required int daysBehind,
  required DateTime today,
  required VibrationService vibrationService,
}) async {
  vibrationService.lightImpact();
  final choice = await Navigator.of(context).push<AdjustPaceResult>(
    MaterialPageRoute(
      builder: (_) => AdjustPacePage(
        days: schedule,
        completedDateIds: completedDateIds,
        daysBehind: daysBehind,
        shared: true,
        today: today,
        vibrationService: vibrationService,
      ),
    ),
  );
  if (choice == null || !context.mounted) return false;
  try {
    final paceService = PlanPaceService(firestore: firestore);
    final adjusted = switch (choice.option) {
      PaceOption.stretch => PlanPace.stretch(
          days: schedule,
          completedDateIds: completedDateIds,
          resumeDate: PlanPace.resumeDate(
            schedule,
            completedDateIds,
            today: today,
          ),
        ),
      PaceOption.keepFinish => PlanPace.redistribute(
          days: schedule,
          completedDateIds: completedDateIds,
          resumeDate: PlanPace.resumeDate(
            schedule,
            completedDateIds,
            today: today,
          ),
          finishDate: PlanPace.finishOf(schedule) ?? today,
        ),
      PaceOption.chaptersPerDay => PlanPace.byChaptersPerDay(
          days: schedule,
          completedDateIds: completedDateIds,
          resumeDate: PlanPace.resumeDate(
            schedule,
            completedDateIds,
            today: today,
          ),
          chaptersPerDay: choice.chaptersPerDay ?? 2,
        ),
      PaceOption.beginAgain => PlanPace.beginAgain(
          days: schedule,
          startDate: PlanPace.resumeDate(
            schedule,
            completedDateIds,
            today: today,
          ),
        ),
    };

    if (!context.mounted) return false;
    final confirmed = await showRebuildConfirmDialog(
      context: context,
      oldDays: schedule,
      newDays: adjusted,
      completedDateIds: completedDateIds,
    );
    if (!confirmed) return false;

    final revision = await paceService.rescheduleGroup(
      uid: uid,
      groupId: groupId,
      adjusted: adjusted,
    );

    final effectiveGroupService =
        groupService ?? GroupService(firestore: firestore);
    final cloudOk = await effectiveGroupService.remapGroupProgressCallable(
      groupId: groupId,
      newDays: adjusted,
    );
    if (cloudOk == false) {
      await effectiveGroupService.applyOwnRemap(
        groupId: groupId,
        uid: uid,
        oldDays: schedule,
        newDays: adjusted,
      );
    }
    await effectiveGroupService.markMemberRemapped(
      groupId: groupId,
      uid: uid,
      revision: revision,
    );

    if (!context.mounted) return true;
    final message = groupName != null
        ? context.l10n.adjustPaceRescheduledGroupNamed(groupName)
        : context.l10n.adjustPaceRescheduledGroup;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
    return true;
  } catch (e, st) {
    ErrorLogger.log(e, st);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.adjustPaceFailed),
        ),
      );
    }
    return false;
  }
}
