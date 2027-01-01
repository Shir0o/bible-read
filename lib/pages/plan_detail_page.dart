import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';
import '../models/group.dart';
import '../models/group_member_progress.dart';
import '../models/group_schedule.dart';
import '../models/reading_plan.dart';
import '../models/reading_plan_progress.dart';
import '../services/catch_up_engine.dart';
import '../services/group_service.dart';
import '../services/habit_lifecycle_service.dart';
import '../services/reading_status_service.dart';
import '../services/reading_plan_service.dart';
import '../services/vibration_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/burst_undo_controller.dart';
import '../widgets/common_styles.dart';
import '../widgets/sub_header.dart';
import '../services/group_streak_service.dart';
import '../services/nudge_service.dart';
import '../theme/breakpoints.dart';
import 'adjust_pace_page.dart';
import 'edit_group_page.dart';
import 'group_members_page.dart';
import 'share_code_page.dart';
import '../widgets/member_presence_stack.dart';
import '../widgets/plan_day_list.dart';
import '../widgets/schedule_preview.dart';
import '../widgets/schedule_screen_view.dart';
import '../widgets/skeleton_loader.dart';
import '../widgets/skeletons/plan_detail_skeleton.dart';
import '../widgets/web_page_parts.dart';
import '../widgets/web_schedule.dart';

class PlanDetailPage extends StatefulWidget {
  final ReadingPlan? plan;
  final FirebaseFirestore? firestore;
  final FirebaseAuth auth;
  final UserPlanProgress? initialProgress;
  final VibrationService vibrationService;
  final HabitLifecycleService? habitLifecycleService;

  // Group schedule mode parameters
  final Group? group;
  final GroupService? groupService;
  final List<GroupSchedule>? initialSchedule;
  final bool isMember;

  /// The page the website's link leads back to; Path unless given.
  final String? backLabel;

  const PlanDetailPage({
    super.key,
    this.plan,
    this.firestore,
    required this.auth,
    this.initialProgress,
    this.vibrationService = const VibrationService(),
    this.habitLifecycleService,
    this.group,
    this.groupService,
    this.initialSchedule,
    this.isMember = false,
    this.backLabel,
  }) : assert(
          plan != null || (group != null && groupService != null),
          'Either plan or group and groupService must be provided',
        );

  @override
  State<PlanDetailPage> createState() => _PlanDetailPageState();
}

class _PlanDetailPageState extends State<PlanDetailPage> {
  ReadingPlanService? _planServiceInstance;
  ReadingPlanService get _planService => _planServiceInstance ??=
      ReadingPlanService(firestore: _effectiveFirestore);

  HabitLifecycleService? _lifecycleService;
  HabitLifecycleService get _habitService =>
      _lifecycleService ??= widget.habitLifecycleService ??
          HabitLifecycleService(
            firestore: _effectiveFirestore,
            planService: widget.plan != null ? _planService : null,
            readingStatusService: ReadingStatusService(
              firestore: _effectiveFirestore,
              auth: widget.auth,
            ),
          );

  FirebaseFirestore get _effectiveFirestore =>
      widget.firestore ??
      widget.groupService?.firestore ??
      FirebaseFirestore.instance;

  // Personal plan streams / state
  late Stream<UserPlanProgress?> _progressStream;
  Set<int>? _optimisticCompletedDays;
  UserPlanProgress? _latestProgress;

  // Group schedule streams / state
  late Stream<List<GroupSchedule>> _groupScheduleStream;
  late Stream<Map<String, int>> _groupProgressStream;
  final Map<String, int> _optimisticGroupProgress = {};
  List<GroupSchedule>? _latestGroupSchedule;
  Map<String, int> _latestGroupProgress = const {};

  /// Coalesces rapid marks into one undoable burst (ADR-0005).
  late final BurstUndoController _burstUndo;
  late final ValueNotifier<bool> _canAdjustNotifier;

  /// The Group's days together, on the website's page.
  Stream<int>? _streak;

  bool get _isGroupMode => widget.group != null;
  bool get _isGroupOwner =>
      widget.group != null &&
      widget.group!.ownerUid == widget.auth.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _burstUndo = BurstUndoController();
    _canAdjustNotifier = ValueNotifier<bool>(
      _isGroupMode
          ? (_isGroupOwner && (widget.initialSchedule?.isNotEmpty ?? false))
          : (widget.initialProgress != null),
    );
    final user = widget.auth.currentUser;

    if (_isGroupMode) {
      _latestGroupSchedule = widget.initialSchedule;
      _groupScheduleStream = widget.groupService!.schedule(widget.group!.id);
      if (user != null) {
        _groupProgressStream = widget.groupService!.userProgressForGroup(
          widget.group!.id,
          user.uid,
        );
      } else {
        _groupProgressStream = Stream.value({});
      }
    } else {
      _latestProgress = widget.initialProgress;
      if (user != null) {
        _progressStream =
            _planService.getPlanProgress(user.uid, widget.plan!.id);
      } else {
        _progressStream = Stream.value(null);
      }
    }
  }

  @override
  void dispose() {
    _canAdjustNotifier.dispose();
    _burstUndo.dispose();
    super.dispose();
  }

  Future<void> _startPlan() async {
    final user = widget.auth.currentUser;
    if (user == null) return;

    final now = DateTime.now();
    final currentYear = now.year;
    final jan1 = DateTime(currentYear, 1, 1);

    final DateTime? pickedDate = await showAppSheet<DateTime>(
      context: context,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gap24, AppSpacing.gap16,
              AppSpacing.gap24, AppSpacing.gap24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.planDetailWhenStart,
                style: AppTextStyles.subtitle(context),
              ),
              const SizedBox(height: AppSpacing.gap24),
              ListTile(
                leading: const Icon(Icons.today),
                title: Text(context.l10n.planDetailStartToday),
                subtitle: Text(_formatDate(now)),
                onTap: () => Navigator.pop(context, now),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.rChip),
                ),
              ),
              if (jan1.isBefore(now)) ...[
                const SizedBox(height: AppSpacing.gap8),
                ListTile(
                  leading: const Icon(Icons.calendar_today),
                  title: Text(context.l10n.planDetailStartJan1),
                  subtitle: Text(context.l10n.planDetailStartJan1Subtitle),
                  onTap: () => Navigator.pop(context, jan1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.rChip),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.gap8),
              ListTile(
                leading: const Icon(Icons.edit_calendar),
                title: Text(context.l10n.planDetailPickDate),
                subtitle: Text(context.l10n.planDetailPickDateSubtitle),
                onTap: () async {
                  final customDate = await showDatePicker(
                    context: context,
                    initialDate: now,
                    firstDate: DateTime(currentYear - 1),
                    lastDate: DateTime(currentYear + 2),
                  );
                  if (context.mounted && customDate != null) {
                    Navigator.pop(context, customDate);
                  }
                },
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.rChip),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (pickedDate != null && widget.plan != null) {
      await _planService.startPlan(
        user.uid,
        widget.plan!.id,
        startDate: pickedDate,
      );
    }
  }

  /// `Jan 5` in English; the locale's own short date otherwise.
  String _formatDate(DateTime date) =>
      formatPlanDateShort(date, planDateLocale(context));

  /// `Mon` in English; the locale's own short weekday otherwise.
  String _formatDayOfWeek(DateTime date) =>
      formatPlanWeekday(date, planDateLocale(context));

  String _dateId(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Infers cadence from the median gap between consecutive schedule dates.
  String _cadenceLabel(List<GroupSchedule> schedule) {
    final l10n = context.l10n;
    if (schedule.length < 2) return l10n.planDetailCadenceToday;
    final gaps = <int>[];
    for (var i = 1; i < schedule.length; i++) {
      gaps.add(schedule[i].date.difference(schedule[i - 1].date).inDays.abs());
    }
    gaps.sort();
    final median = gaps[gaps.length ~/ 2];
    return median >= 4
        ? l10n.planDetailCadenceThisWeek
        : l10n.planDetailCadenceToday;
  }

  Widget _buildSharedPlanBadge(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final count = widget.group?.memberCount ?? 1;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.gap16),
      child: Row(
        children: [
          Container(
            height: 24,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap8),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppSpacing.rChip),
            ),
            alignment: Alignment.center,
            child: Text(
              context.l10n.planDetailSharedPlan,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.primary,
                letterSpacing: 0.2,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.gap8),
          Text(
            context.l10n.planDetailReadersOnSchedule(count),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Future<void> _handleAdjustPersonalPace() async {
    final user = widget.auth.currentUser;
    if (user == null || widget.plan == null) return;
    final progress = _latestProgress;
    if (progress == null) return;
    final effectiveProgress = UserPlanProgress(
      planId: widget.plan!.id,
      userId: user.uid,
      startDate: progress.startDate,
      completedDays:
          (_optimisticCompletedDays ?? progress.completedDays).toList(),
    );
    final applied = await adjustPersonalPace(
      context,
      firestore: _effectiveFirestore,
      uid: user.uid,
      plan: widget.plan!,
      progress: effectiveProgress,
      today: DateTime.now(),
      vibrationService: widget.vibrationService,
    );
    if (applied && mounted) {
      setState(() {
        _optimisticCompletedDays = null;
      });
    }
  }

  Future<void> _handleAdjustSharedPace() async {
    final user = widget.auth.currentUser;
    if (user == null ||
        widget.group == null ||
        !_isGroupMode ||
        !_isGroupOwner) {
      return;
    }
    final schedule = _latestGroupSchedule;
    if (schedule == null || schedule.isEmpty) return;

    final progress = {
      ..._latestGroupProgress,
      ..._optimisticGroupProgress,
    };
    final completedIds = <String>{};
    for (final s in schedule) {
      final dateId = _dateId(s.date);
      final count = progress[dateId] ?? 0;
      final isRead =
          s.chapters.isEmpty ? count > 0 : count >= s.chapters.length;
      if (isRead) completedIds.add(dateId);
    }
    final status = CatchUpEngine.forGroupSchedule(
      schedule,
      completedIds,
      today: DateTime.now(),
    );

    final applied = await adjustSharedPace(
      context,
      firestore: _effectiveFirestore,
      groupService: widget.groupService,
      groupName: widget.group!.name,
      uid: user.uid,
      groupId: widget.group!.id,
      schedule: schedule,
      completedDateIds: completedIds,
      daysBehind: status.missedCount,
      today: DateTime.now(),
      vibrationService: widget.vibrationService,
    );
    if (applied && mounted) {
      setState(() {
        _optimisticGroupProgress.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final title = _isGroupMode ? widget.group!.name : widget.plan!.title;

    if (Breakpoints.web) {
      return Scaffold(
        backgroundColor: colorScheme.surface,
        body: WebSubPage(
          backLabel: widget.backLabel ?? context.l10n.journeyTitle,
          title: title,
          child: _isGroupMode
              ? _buildGroupBody(context)
              : _buildPersonalBody(context),
        ),
      );
    }

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            SubHeader(
              title: title,
              onBack: () => Navigator.of(context).pop(),
              right: ValueListenableBuilder<bool>(
                valueListenable: _canAdjustNotifier,
                builder: (context, canAdjust, _) {
                  if (!canAdjust) return const SizedBox.shrink();
                  return IconButton(
                    icon: const Icon(Icons.tune),
                    tooltip: context.l10n.planDetailAdjustPace,
                    onPressed: _isGroupMode
                        ? _handleAdjustSharedPace
                        : _handleAdjustPersonalPace,
                  );
                },
              ),
            ),
            Expanded(
              child: _isGroupMode
                  ? _buildGroupBody(context)
                  : _buildPersonalBody(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupBody(BuildContext context) {
    return StreamBuilder<List<GroupSchedule>>(
      stream: _groupScheduleStream,
      initialData: widget.initialSchedule,
      builder: (context, scheduleSnapshot) {
        if (scheduleSnapshot.hasError) {
          return Center(
            child: Text(
              context.l10n.planDetailError('${scheduleSnapshot.error}'),
            ),
          );
        }
        return SnapshotSkeleton<List<GroupSchedule>>(
          snapshot: scheduleSnapshot,
          skeleton: const PlanDetailSkeleton(),
          builder: (context, fullSchedule) {
            if (fullSchedule.isEmpty) {
              return Center(child: Text(context.l10n.planDetailNoSchedule));
            }

            fullSchedule.sort((a, b) => a.date.compareTo(b.date));

            return StreamBuilder<Map<String, int>>(
              stream: _groupProgressStream,
              builder: (context, progressSnapshot) {
                if (progressSnapshot.hasError) {
                  return _buildGroupScheduleBody(
                    context,
                    fullSchedule,
                    const {},
                    settled: false,
                  );
                }
                return SnapshotSkeleton<Map<String, int>>(
                  snapshot: progressSnapshot,
                  skeleton: const PlanDetailSkeleton(),
                  builder: (context, remoteProgress) => _buildGroupScheduleBody(
                    context,
                    fullSchedule,
                    remoteProgress,
                    settled: true,
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildGroupScheduleBody(
    BuildContext context,
    List<GroupSchedule> fullSchedule,
    Map<String, int> remoteProgress, {
    required bool settled,
  }) {
    if (settled) {
      final toRemove = <String>[];
      _optimisticGroupProgress.forEach((dateId, value) {
        if (remoteProgress[dateId] == value) {
          toRemove.add(dateId);
        }
      });
      for (final id in toRemove) {
        _optimisticGroupProgress.remove(id);
      }
    }

    final progress = {...remoteProgress, ..._optimisticGroupProgress};

    final completedIds = <String>{};
    for (final s in fullSchedule) {
      final dateId = _dateId(s.date);
      final count = progress[dateId] ?? 0;
      final isRead =
          s.chapters.isEmpty ? count > 0 : count >= s.chapters.length;
      if (isRead) completedIds.add(dateId);
    }
    _latestGroupSchedule = fullSchedule;
    _latestGroupProgress = remoteProgress;

    final canAdjustGroup = _isGroupOwner && fullSchedule.isNotEmpty;
    if (_canAdjustNotifier.value != canAdjustGroup) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _canAdjustNotifier.value = canAdjustGroup;
      });
    }

    final status = CatchUpEngine.forGroupSchedule(
      fullSchedule,
      completedIds,
      today: DateTime.now(),
    );

    if (Breakpoints.web) {
      return _buildWebGroup(context, status, fullSchedule);
    }

    return ScheduleScreenView(
      status: status,
      title: widget.group!.name,
      isGroup: true,
      readOnly: !widget.isMember,
      header: _buildSharedPlanBadge(context),
      onMarkMonth: (month) =>
          _markGroupMonth(month, fullSchedule, completedIds),
      onToggle: (i) {
        final s = fullSchedule[i];
        final isRead = completedIds.contains(_dateId(s.date));
        unawaited(_handleGroupToggle(s, isRead));
      },
      todayAnchorBuilder: (_) => _buildTodayAnchor(
        fullSchedule,
        fullSchedule[status.currentIndex],
        completedIds,
      ),
    );
  }

  Widget _buildTodayAnchor(
    List<GroupSchedule> fullSchedule,
    GroupSchedule schedule,
    Set<String> completedIds,
  ) {
    final isRead = completedIds.contains(_dateId(schedule.date));
    return _TodayAnchorCard(
      group: widget.group!,
      groupService: widget.groupService!,
      schedule: schedule,
      isRead: isRead,
      isMember: widget.isMember,
      currentUid: widget.auth.currentUser?.uid,
      cadenceLabel: _cadenceLabel(fullSchedule),
      dateLabel:
          '${_formatDayOfWeek(schedule.date)} ${_formatDate(schedule.date)}',
      onToggle: () => unawaited(_handleGroupToggle(schedule, isRead)),
    );
  }

  /// The website's layout of a Group's plan.
  Widget _buildWebGroup(
    BuildContext context,
    CatchUpStatus status,
    List<GroupSchedule> fullSchedule,
  ) {
    final l10n = context.l10n;
    final group = widget.group!;
    final completedIds = {
      for (final entry in status.entries)
        if (entry.completed) _dateId(entry.date),
    };
    final current = status.currentEntry;
    // Today's reading stays up once it is read, so that it can be undone.
    final showToday = current != null &&
        (!current.completed ||
            DateUtils.isSameDay(current.date, DateTime.now()));
    void open(Widget page) {
      widget.vibrationService.lightImpact();
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    }

    return WebGroupScheduleView(
      status: status,
      readOnly: !widget.isMember,
      streak: _streak ??= GroupStreakService(firestore: _effectiveFirestore)
          .watchStreak(group, today: DateTime.now()),
      onAdjustPace: _isGroupOwner ? _handleAdjustSharedPace : null,
      onToggle: (i) => unawaited(
        _handleGroupToggle(fullSchedule[i], status.entries[i].completed),
      ),
      todayCard: showToday
          ? _buildTodayAnchor(
              fullSchedule,
              fullSchedule[status.currentIndex],
              completedIds,
            )
          : null,
      links: [
        if (widget.isMember) ...[
          WebLinkRow(
            title: l10n.groupMembersTitle,
            subtitle: l10n.webGroupPeople(group.memberCount),
            onTap: () => open(
              GroupMembersPage(
                group: group,
                groupService: widget.groupService!,
                nudgeService: NudgeService(firestore: _effectiveFirestore),
                auth: widget.auth,
                vibrationService: widget.vibrationService,
              ),
            ),
          ),
          WebLinkRow(
            title: l10n.groupMembersInvitePeople,
            subtitle: l10n.groupMembersShareLinkOrCode,
            onTap: () => open(
              ShareCodePage(
                group: group,
                groupService: widget.groupService!,
                vibrationService: widget.vibrationService,
              ),
            ),
          ),
          WebLinkRow(
            title: l10n.groupMembersGroupSettings,
            subtitle: l10n.groupMembersGroupSettingsDetail,
            divider: false,
            onTap: () => open(
              EditGroupPage(
                group: group,
                groupService: widget.groupService!,
                auth: widget.auth,
                vibrationService: widget.vibrationService,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPersonalBody(BuildContext context) {
    return StreamBuilder<UserPlanProgress?>(
      stream: _progressStream,
      initialData: widget.initialProgress,
      builder: (context, snapshot) {
        final isLoading = snapshot.connectionState == ConnectionState.waiting &&
            snapshot.data == null;
        final streamProgress = snapshot.data;
        final isStarted = streamProgress != null;
        _latestProgress = streamProgress;

        final canAdjustPersonal = isStarted;
        if (_canAdjustNotifier.value != canAdjustPersonal) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _canAdjustNotifier.value = canAdjustPersonal;
          });
        }

        return SkeletonLoader(
          loading: isLoading,
          minTime: const Duration(milliseconds: 1000),
          skeleton: const PlanDetailSkeleton(),
          child: _PlanDetailContent(
            plan: widget.plan!,
            progress: streamProgress,
            isStarted: isStarted,
            optimisticCompletedDays: _optimisticCompletedDays,
            onToggleDay: _toggleDay,
            onStartPlan: _startPlan,
            onMarkMonth: _markMonth,
            onAdjustPace: _handleAdjustPersonalPace,
            formatDate: _formatDate,
            formatDayOfWeek: _formatDayOfWeek,
          ),
        );
      },
    );
  }

  Future<void> _handleGroupToggle(
    GroupSchedule schedule,
    bool isRead, {
    bool coupleHabit = true,
  }) async {
    if (!widget.isMember) return;

    final user = widget.auth.currentUser;
    if (user == null) return;

    final dateId = _dateId(schedule.date);
    final previousOptimistic = _optimisticGroupProgress[dateId];

    unawaited(widget.vibrationService.lightImpact());

    setState(() {
      _optimisticGroupProgress[dateId] =
          !isRead ? (schedule.chapters.length.clamp(1, 999)) : 0;
    });

    final success = await widget.groupService!.toggleReadStatus(
      groupId: widget.group!.id,
      uid: user.uid,
      schedule: schedule,
      read: !isRead,
    );

    if (!mounted) return;
    if (!success) {
      setState(() {
        if (previousOptimistic == null) {
          _optimisticGroupProgress.remove(dateId);
        } else {
          _optimisticGroupProgress[dateId] = previousOptimistic;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.planDetailReadStatusFailed)),
      );
      return;
    }

    if (!isRead) {
      if (mounted) {
        if (coupleHabit) {
          await _habitService.coupleWithBurst(
            context: context,
            user: user,
            burstController: _burstUndo,
            onUndo: () => _handleGroupToggle(schedule, true),
            onMessage: _showSnack,
          );
        } else {
          await _habitService.registerBurstMark(
            context: context,
            user: user,
            burstController: _burstUndo,
            onUndo: () => _handleGroupToggle(schedule, true),
          );
        }
      }
    }
  }

  Future<void> _markGroupMonth(
    DateTime month,
    List<GroupSchedule> fullSchedule,
    Set<String> completedIds,
  ) async {
    final user = widget.auth.currentUser;
    if (user == null || !widget.isMember) return;

    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    final unreadInMonth = fullSchedule.where((s) {
      final sDate = DateTime(s.date.year, s.date.month, s.date.day);
      return s.date.year == month.year &&
          s.date.month == month.month &&
          !sDate.isAfter(todayDate) &&
          !completedIds.contains(_dateId(s.date));
    }).toList();

    if (unreadInMonth.isEmpty) return;

    for (final schedule in unreadInMonth) {
      await _handleGroupToggle(schedule, false, coupleHabit: false);
    }

    if (!mounted) return;
    await _habitService.coupleMonthWithBurst(
      context: context,
      user: user,
      burstController: _burstUndo,
    );
  }

  Future<void> _toggleDay(
    int dayNumber,
    bool wasCompleted,
    Set<int> completedDays, {
    bool coupleHabit = true,
  }) async {
    final user = widget.auth.currentUser;
    if (user == null || widget.plan == null) return;

    unawaited(widget.vibrationService.lightImpact());

    final previousOptimistic = _optimisticCompletedDays != null
        ? Set<int>.from(_optimisticCompletedDays!)
        : (await _planService.getPlanProgress(user.uid, widget.plan!.id).first)
                ?.completedDays
                .toSet() ??
            {};

    final newCompletedDays = Set<int>.from(completedDays);
    if (wasCompleted) {
      newCompletedDays.remove(dayNumber);
    } else {
      newCompletedDays.add(dayNumber);
    }

    setState(() {
      _optimisticCompletedDays = newCompletedDays;
    });

    try {
      if (wasCompleted) {
        await _planService.unmarkDayComplete(
          user.uid,
          widget.plan!.id,
          dayNumber,
        );
      } else {
        await _planService.markDayComplete(
            user.uid, widget.plan!.id, dayNumber);
        if (!mounted) return;
        if (coupleHabit) {
          await _habitService.coupleWithBurst(
            context: context,
            user: user,
            burstController: _burstUndo,
            onUndo: () => _undoDay(dayNumber, newCompletedDays),
            onMessage: _showSnack,
          );
        } else {
          await _habitService.registerBurstMark(
            context: context,
            user: user,
            burstController: _burstUndo,
            onUndo: () => _undoDay(dayNumber, newCompletedDays),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _optimisticCompletedDays = previousOptimistic;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.planDetailProgressFailed),
          ),
        );
      }
      return;
    }
  }

  /// Undoes one mark of a burst: un-marks the day.
  void _undoDay(int dayNumber, Set<int> completedDays) {
    _toggleDay(dayNumber, true, completedDays);
  }

  /// Marks every uncompleted day of [month] up to and including today as one
  /// burst (ADR-0005). [days] is the day numbers to mark, computed by the
  /// content (which owns the start date). Couples the habit once, silently.
  Future<void> _markMonth(List<int> days) async {
    final user = widget.auth.currentUser;
    if (user == null) return;
    if (days.isEmpty) return;

    final completed = _optimisticCompletedDays ??
        (await _planService.getPlanProgress(user.uid, widget.plan!.id).first)
            ?.completedDays
            .toSet() ??
        {};

    var running = Set<int>.from(completed);
    for (final day in days) {
      await _toggleDay(day, false, running, coupleHabit: false);
      running = Set<int>.from(running)..add(day);
    }

    // Couple once, silently: the burst toast is the only feedback.
    if (!mounted) return;
    await _habitService.coupleMonthWithBurst(
      context: context,
      user: user,
      burstController: _burstUndo,
    );
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _PlanDetailContent extends StatefulWidget {
  final ReadingPlan plan;
  final UserPlanProgress? progress;
  final bool isStarted;
  final Set<int>? optimisticCompletedDays;
  final Function(int, bool, Set<int>) onToggleDay;
  final VoidCallback onStartPlan;
  final void Function(List<int> days)? onMarkMonth;
  final VoidCallback onAdjustPace;
  final String Function(DateTime) formatDate;
  final String Function(DateTime) formatDayOfWeek;

  const _PlanDetailContent({
    required this.plan,
    required this.progress,
    required this.isStarted,
    this.optimisticCompletedDays,
    required this.onToggleDay,
    required this.onStartPlan,
    this.onMarkMonth,
    required this.onAdjustPace,
    required this.formatDate,
    required this.formatDayOfWeek,
  });

  @override
  State<_PlanDetailContent> createState() => _PlanDetailContentState();
}

class _PlanDetailContentState extends State<_PlanDetailContent> {
  final Map<int, GlobalKey> _itemKeys = {};

  /// In the not-started preview, whether the full schedule list is expanded.
  bool _showFullSchedule = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (!widget.isStarted) {
      return _buildNotStartedState(context, colorScheme);
    }

    final completedDays = widget.optimisticCompletedDays ??
        widget.progress?.completedDays.toSet() ??
        {};
    final startDate = widget.progress!.startDate;

    // Drive the shared, design-matched schedule view from the same catch-up
    // engine the group page uses. Apply optimistic completion so toggles feel
    // instant; `ScheduleEntry.index` is the plan day number, so `onToggle`
    // routes straight back to `onToggleDay` (which honors the habit coupling).
    final status = CatchUpEngine.forPersonalPlan(
      widget.plan,
      UserPlanProgress(
        planId: widget.plan.id,
        userId: widget.progress!.userId,
        startDate: startDate,
        completedDays: completedDays.toList(),
      ),
      today: DateTime.now(),
    );

    void markMonth(DateTime month) {
      // Days in [month] up to and including today that are still unmarked
      // (ADR-0005 marks up to today, never ahead). Dates come from the
      // start date, not the day number.
      final today = DateTime.now();
      final days = <int>[];
      for (final day in widget.plan.schedule) {
        final date = startDate.add(Duration(days: day.day - 1));
        if (date.year == month.year &&
            date.month == month.month &&
            !date.isAfter(today) &&
            !completedDays.contains(day.day)) {
          days.add(day.day);
        }
      }
      if (days.isNotEmpty) widget.onMarkMonth?.call(days);
    }

    void toggle(int i) {
      final entry = status.entries[i];
      widget.onToggleDay(entry.index, entry.completed, completedDays);
    }

    if (Breakpoints.web) {
      return WebScheduleView(
        status: status,
        onToggle: toggle,
        onMarkMonth: markMonth,
        onAdjustPace: widget.onAdjustPace,
      );
    }

    return ScheduleScreenView(
      status: status,
      title: widget.plan.title,
      isGroup: false,
      onMarkMonth: markMonth,
      header: Padding(
        padding: const EdgeInsets.only(
            bottom: AppSpacing.gap4,
            left: AppSpacing.gap4,
            right: AppSpacing.gap4),
        child: Text(
          widget.plan.description,
          style: AppTextStyles.body(
            context,
          ).copyWith(color: colorScheme.onSurfaceVariant),
        ),
      ),
      onToggle: toggle,
    );
  }

  Widget _buildNotStartedState(BuildContext context, ColorScheme colorScheme) {
    return SingleChildScrollView(
      // The website's page brings its own padding and scrolling.
      physics: Breakpoints.web ? const NeverScrollableScrollPhysics() : null,
      padding: Breakpoints.web
          ? EdgeInsets.zero
          : const EdgeInsets.all(AppSpacing.gap16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.gap16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.plan.description,
                  style: AppTextStyles.body(
                    context,
                  ).copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.gap24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: widget.onStartPlan,
                    icon: const Icon(Icons.play_arrow),
                    label: Text(context.l10n.planDetailStartThisPlan),
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          const SizedBox(height: AppSpacing.gap8),
          SchedulePreview(
            status: CatchUpEngine.forPersonalPlan(
              widget.plan,
              UserPlanProgress(
                planId: widget.plan.id,
                userId: '',
                startDate: DateTime.now(),
                completedDays: const [],
              ),
              today: DateTime.now(),
            ),
            title: widget.plan.title,
            onViewFull: _showFullSchedule
                ? null
                : () => setState(() => _showFullSchedule = true),
          ),
          if (_showFullSchedule) ...[
            const SizedBox(height: AppSpacing.gap16),
            _buildSectionHeader(context, context.l10n.planDetailFullSchedule),
            ...widget.plan.schedule.map(
              (day) => _buildScheduleItem(
                context,
                day,
                DateTime.now(),
                {},
                isStarted: false,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    String title, {
    bool isHighlight = false,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(
          left: AppSpacing.gap8, bottom: AppSpacing.gap8, top: AppSpacing.gap8),
      child: Text(
        title.toUpperCase(),
        style: theme.textTheme.labelMedium?.copyWith(
          color:
              isHighlight ? colorScheme.primary : colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _buildScheduleItem(
    BuildContext context,
    ReadingPlanDay day,
    DateTime startDate,
    Set<int> completedDays, {
    bool isPast = false,
    bool isStarted = true,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isCompleted = completedDays.contains(day.day);
    final date = startDate.add(Duration(days: day.day - 1));
    final opacity = (isPast || isCompleted) ? 0.7 : 1.0;

    final key = _itemKeys.putIfAbsent(day.day, () => GlobalKey());

    return Opacity(
      key: key,
      opacity: opacity,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.gap8),
        decoration: BoxDecoration(
          color: isCompleted
              ? colorScheme.surfaceContainerHigh
              : colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(AppSpacing.rInset),
        ),
        child: InkWell(
          onTap: !isStarted
              ? null
              : () => widget.onToggleDay(day.day, isCompleted, completedDays),
          borderRadius: BorderRadius.circular(AppSpacing.rInset),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.gap16),
            child: Row(
              children: [
                SizedBox(
                  width: 56,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.formatDate(date),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        widget.formatDayOfWeek(date),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.outline,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.gap16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.planDetailDayNumber(day.day),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap2),
                      Text(
                        day.readings.map(context.bibleRef).join(', '),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: colorScheme.onSurface.withValues(alpha: 0.8),
                          decoration:
                              isCompleted ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isCompleted)
                  Icon(Icons.check_circle, color: colorScheme.primary, size: 24)
                else
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colorScheme.outline.withValues(alpha: 0.4),
                        width: 1,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "with your group" anchor for the current reading — shows member presence
/// (who has already read it) and a warm "I read this with the group" action.
/// Ports the design's `TodayAnchor` (schedule.jsx) for issue #721.
class _TodayAnchorCard extends StatelessWidget {
  final Group group;
  final GroupService groupService;
  final GroupSchedule schedule;
  final bool isRead;
  final bool isMember;
  final String? currentUid;
  final String cadenceLabel;
  final String dateLabel;
  final VoidCallback onToggle;

  const _TodayAnchorCard({
    required this.group,
    required this.groupService,
    required this.schedule,
    required this.isRead,
    required this.isMember,
    required this.currentUid,
    required this.cadenceLabel,
    required this.dateLabel,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (Breakpoints.web) {
      final phone = Breakpoints.of(context) == ScreenSize.phone;
      return WebCard(
        padding: EdgeInsets.all(phone ? AppSpacing.gap20 : AppSpacing.gap24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.planDetailWithYourGroup(cadenceLabel),
              style: theme.textTheme.titleSmall
                  ?.copyWith(color: colorScheme.primary),
            ),
            const SizedBox(height: AppSpacing.gap4),
            Text(
              webPassage(context, schedule.chapters),
              style: webSerif(context, phone ? 38 : 48, height: 1.15),
            ),
            const SizedBox(height: AppSpacing.gap16),
            _buildPresence(context),
            if (isMember) ...[
              const SizedBox(height: AppSpacing.gap20),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: _buildAction(context),
              ),
            ],
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.gap8),
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: AppColors.of(context).primarySoft,
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
        border: Border.all(color: AppColors.of(context).primaryLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.planDetailWithYourGroup(cadenceLabel),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.primary,
                  letterSpacing: 0.3,
                ),
              ),
              Text(
                dateLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.outline,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.gap8),
          Text(
            schedule.chapters.map(context.bibleRef).join(', '),
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.gap12),
          _buildPresence(context),
          const SizedBox(height: AppSpacing.gap16),
          if (isMember) _buildAction(context),
        ],
      ),
    );
  }

  Widget _buildPresence(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return StreamBuilder<List<GroupMemberProgressData>>(
      stream: groupService.memberDailyCompletion(group.id, date: schedule.date),
      builder: (context, snapshot) {
        final readers = (snapshot.data ?? [])
            .where((m) => m.completion >= 1.0 && m.uid != currentUid)
            .toList();

        final l10n = context.l10n;
        final names =
            readers.take(2).map((r) => r.name.split(' ').first).toList();
        final more = readers.length - names.length;
        final String label;
        if (readers.isEmpty) {
          label = l10n.planDetailBeFirst;
        } else if (names.length == 1) {
          label = l10n.planDetailPresenceOne(names[0]);
        } else if (more <= 0) {
          label = l10n.planDetailPresenceTwo(names[0], names[1]);
        } else {
          label = l10n.planDetailPresenceMore(names[0], names[1], more);
        }

        return Row(
          children: [
            if (readers.isNotEmpty) ...[
              MemberPresenceStack(
                members: readers,
                size: Breakpoints.web ? 36 : 26,
                max: 4,
                showDoneBadge: false,
              ),
              const SizedBox(width: AppSpacing.gap12),
            ],
            Expanded(
              child: Text(
                label,
                style: (Breakpoints.web
                        ? theme.textTheme.bodyLarge
                        : theme.textTheme.labelMedium)
                    ?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAction(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (!isRead) {
      return SizedBox(
        width: double.infinity,
        height: Breakpoints.web ? 54 : 48,
        child: FilledButton.icon(
          onPressed: onToggle,
          icon: const Icon(Icons.check, size: 18),
          label: Text(
            context.l10n.planDetailReadWithGroup,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(AppSpacing.rInset),
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gap12, vertical: AppSpacing.gap12),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(AppSpacing.rInset),
          border: Border.all(
            color: colorScheme.primary.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colorScheme.primary,
              ),
              child: Icon(Icons.check,
                  size: AppSpacing.iconSm, color: colorScheme.onPrimary),
            ),
            const SizedBox(width: AppSpacing.gap12),
            Expanded(
              child: Text(
                context.l10n.planDetailReadWithGroupToday,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.close,
                    size: AppSpacing.iconSm, color: colorScheme.primary),
                const SizedBox(width: AppSpacing.gap4),
                Text(
                  context.l10n.planDetailUndo,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
