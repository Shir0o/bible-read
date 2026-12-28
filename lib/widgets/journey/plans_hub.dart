import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../theme/breakpoints.dart';

import '../../models/group_member_progress.dart';
import '../../services/plan_generator.dart';
import '../../services/active_reading_aggregator.dart';
import '../../services/catch_up_engine.dart';
import '../../services/error_logger.dart';
import '../../services/nudge_service.dart';
import '../../services/group_service.dart';
import '../../services/reading_plan_service.dart';
import '../../services/user_preferences_service.dart';
import '../../services/vibration_service.dart';
import '../catch_up_status_row.dart';
import '../common_styles.dart';
import '../focus_ring_ink_well.dart';
import '../member_presence_stack.dart';
import '../../pages/adjust_pace_page.dart';
import '../../pages/create_plan_page.dart';
import '../../pages/group_members_page.dart';
import '../../pages/plan_detail_page.dart';
import '../../services/plan_pace_service.dart';
import '../skeleton_loader.dart';
import '../skeletons/plans_hub_skeleton.dart';
import '../web_page_parts.dart';

/// The Path tab's plan hub — a single list of *everything* the user is
/// reading: their personal plans ("On your own") and the Shared plans of
/// Groups they belong to ("Together"), each as a rich card tagged with its
/// lifecycle state, with per-card actions (continue, pin as Home primary,
/// edit, leave/manage). Completed plans collapse into a "Finished" list and
/// left (archived) plans into an "Archived" list with restore and permanent
/// delete. Embedded in [JourneyPage]; there is no pushed "My Reading Plans"
/// page and no duplicate of it anywhere (#808, #811).
class PlansHub extends StatefulWidget {
  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final GroupService groupService;
  final ReadingPlanService readingPlanService;
  final UserPreferencesService userPreferencesService;
  final VibrationService vibrationService;
  final DateTime Function() dateProvider;
  final ActiveReadingAggregator? activeReadingAggregator;

  /// Told after each load whether there is no active plan to show.
  final ValueChanged<bool>? onEmptyChanged;

  const PlansHub({
    super.key,
    required this.firestore,
    required this.auth,
    required this.groupService,
    required this.readingPlanService,
    required this.userPreferencesService,
    required this.vibrationService,
    required this.dateProvider,
    this.activeReadingAggregator,
    this.onEmptyChanged,
  });

  @override
  State<PlansHub> createState() => PlansHubState();
}

class PlansHubState extends State<PlansHub> {
  bool _loading = true;
  List<ActivePersonalReading> _personal = [];
  List<ActiveGroupReading> _groups = [];
  String? _pinnedReadingId;

  late final ActiveReadingAggregator _aggregator;

  final Set<StreamSubscription<dynamic>> _watchSubs = {};
  Timer? _reloadTimer;
  bool _watchStarted = false;
  bool _loadInFlight = false;
  bool _reloadQueued = false;

  @override
  void initState() {
    super.initState();
    _aggregator = widget.activeReadingAggregator ??
        ActiveReadingAggregator(
          readingPlanService: widget.readingPlanService,
          groupService: widget.groupService,
          paceService: PlanPaceService(firestore: widget.firestore),
          userPreferencesService: widget.userPreferencesService,
          dateProvider: widget.dateProvider,
          firestore: widget.firestore,
        );
    _load().whenComplete(() {
      if (mounted) _startWatching();
    });
  }

  Future<void> _load() async {
    final uid = widget.auth.currentUser?.uid;
    if (uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (_loadInFlight) {
      _reloadQueued = true;
      return;
    }
    _loadInFlight = true;

    final today = widget.dateProvider();

    try {
      // Pinned-reading preference (best-effort).
      String? pinned;
      try {
        final prefs = await widget.userPreferencesService.fetchPreferences(uid);
        pinned = prefs.pinnedReadingId;
      } catch (e, st) {
        ErrorLogger.log(e, st);
      }

      // Active readings (personal plans + group schedules) via deep aggregator
      final snapshot = await _aggregator.fetch(
        uid,
        today: today,
        pinnedReadingId: pinned,
      );

      if (mounted) {
        setState(() {
          _personal = snapshot.personalPlans;
          _groups = snapshot.groupReadings;
          _pinnedReadingId = pinned;
          _loading = false;
        });
        widget.onEmptyChanged?.call(
          _personal.every((r) => r.state == PlanLifecycle.complete) &&
              _groups.every((r) => r.state == PlanLifecycle.complete),
        );
      }
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (mounted) setState(() => _loading = false);
    } finally {
      _loadInFlight = false;
      if (_reloadQueued) {
        _reloadQueued = false;
        _scheduleReload();
      }
    }
  }

  void _startWatching() {
    if (_watchStarted) return;
    _watchStarted = true;
    final uid = widget.auth.currentUser?.uid;
    if (uid == null) return;

    _watchSubs.add(
      _aggregator
          .watch(
            uid,
            dateProvider: widget.dateProvider,
            pinnedReadingId: _pinnedReadingId,
          )
          .listen(
            (_) => _scheduleReload(),
            onError: (Object e, StackTrace st) => ErrorLogger.log(e, st),
          ),
    );
  }

  void _scheduleReload() {
    _reloadTimer?.cancel();
    _reloadTimer = Timer(
      const Duration(milliseconds: 300),
      () {
        if (mounted) unawaited(_load());
      },
    );
  }

  @override
  void dispose() {
    _reloadTimer?.cancel();
    for (final subscription in _watchSubs) {
      subscription.cancel();
    }
    super.dispose();
  }

  /// Reloads the hub's plan lists. Called by the embedding page's
  /// RefreshIndicator so a pull refreshes the whole tab.
  Future<void> reload() => _load();

  // ---- Actions ------------------------------------------------------------

  Future<void> _togglePin(String pinKey) async {
    final uid = widget.auth.currentUser?.uid;
    if (uid == null) return;
    widget.vibrationService.lightImpact();
    final previous = _pinnedReadingId;
    final next = _pinnedReadingId == pinKey ? null : pinKey;
    // Optimistic.
    setState(() => _pinnedReadingId = next);
    try {
      final prefs = await widget.userPreferencesService.fetchPreferences(uid);
      await widget.userPreferencesService.updatePreferences(
        uid,
        next == null
            ? prefs.copyWith(clearPinnedReadingId: true)
            : prefs.copyWith(pinnedReadingId: next),
      );
    } catch (e, st) {
      ErrorLogger.log(e, st);
      // Roll back so the card doesn't show a pin that wasn't persisted.
      if (mounted) {
        setState(() => _pinnedReadingId = previous);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.plansHubPinFailed)),
        );
      }
    }
  }

  Future<void> _editPlan(ActivePersonalReading row) async {
    widget.vibrationService.lightImpact();
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreatePlanPage(
          firestore: widget.firestore,
          auth: widget.auth,
          vibrationService: widget.vibrationService,
          editingPlan: row.plan,
          editingProgress: row.progress,
        ),
      ),
    );
    if (changed == true && mounted) await _load();
  }

  /// Adjust pace on a personal plan (#810): the three options run against
  /// the plan's dated schedule, and the chosen one is persisted in place.
  Future<void> _adjustPersonalPace(ActivePersonalReading row) async {
    final uid = widget.auth.currentUser?.uid;
    if (uid == null) return;
    final applied = await adjustPersonalPace(
      context,
      firestore: widget.firestore,
      uid: uid,
      plan: row.plan,
      progress: row.progress,
      today: widget.dateProvider(),
      vibrationService: widget.vibrationService,
    );
    if (applied && mounted) await _load();
  }

  /// Adjust pace on a Shared plan: owner adjusts the Group schedule for everyone.
  Future<void> _adjustSharedPace(ActiveGroupReading row) async {
    final uid = widget.auth.currentUser?.uid;
    if (uid == null || !_isOwner(row)) return;
    final today = widget.dateProvider();
    final applied = await adjustSharedPace(
      context,
      firestore: widget.firestore,
      groupService: widget.groupService,
      groupName: row.group.name,
      uid: uid,
      groupId: row.group.id,
      schedule: row.schedule,
      completedDateIds: row.completedDateIds,
      daysBehind: row.status.missedCount,
      today: today,
      vibrationService: widget.vibrationService,
    );
    if (applied && mounted) await _load();
  }

  /// Asks before a plan is deleted or left.
  Future<bool> _confirm({
    required String title,
    required String body,
    required String accept,
  }) async {
    if (Breakpoints.web) {
      return await showWebDialog<bool>(
            context: context,
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: webSerif(context, 26)),
                const SizedBox(height: AppSpacing.gap8),
                Text(
                  body,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: AppSpacing.gap24),
                Wrap(
                  spacing: AppSpacing.gap8,
                  runSpacing: AppSpacing.gap8,
                  children: [
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: AppButtonStyles.destructiveFilled(context),
                      child: Text(accept),
                    ),
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(context.l10n.plansHubCancel),
                    ),
                  ],
                ),
              ],
            ),
          ) ??
          false;
    }
    return await showDialog<bool>(
          context: context,
          barrierColor: AppColors.of(context).scrim,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(body),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.l10n.plansHubCancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: AppButtonStyles.destructiveText(context),
                child: Text(accept),
              ),
            ],
          ),
        ) ??
        false;
  }

  /// Confirms deleting a personal plan.
  Future<void> _confirmDeletePersonalPlan(ActivePersonalReading row) async {
    final confirm = await _confirm(
      title: context.l10n.plansHubDeletePlanTitle(row.plan.title),
      body: context.l10n.plansHubDeletePlanBody,
      accept: context.l10n.plansHubDelete,
    );
    if (!confirm || !mounted) return;
    final uid = widget.auth.currentUser?.uid;
    if (uid == null) return;
    widget.vibrationService.lightImpact();
    try {
      await widget.readingPlanService.leavePlan(uid, row.plan.id);
      if (mounted) await _load();
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (!mounted) return;
      // A delete can commit on the server while the client receives an error
      // (for example, a lost acknowledgement). Only report failure if the
      // progress document is still there.
      if (await _personalPlanIsGone(uid, row.plan.id)) {
        if (mounted) await _load();
        return;
      }
      if (mounted) {
        _showSnack(context.l10n.plansHubDeletePlanFailed(row.plan.title));
      }
    }
  }

  /// Confirms deleting (for owner) or leaving (for member) a shared group plan.
  Future<void> _confirmRemoveGroup(ActiveGroupReading row) async {
    final owner = _isOwner(row);
    final confirm = await _confirm(
      title: owner
          ? context.l10n.plansHubDeleteGroupTitle(row.group.name)
          : context.l10n.plansHubLeaveGroupTitle(row.group.name),
      body: owner
          ? context.l10n.plansHubDeleteGroupBody
          : context.l10n.plansHubLeaveGroupBody,
      accept: owner ? context.l10n.plansHubDelete : context.l10n.plansHubLeave,
    );
    if (!confirm || !mounted) return;
    final uid = widget.auth.currentUser?.uid;
    if (uid == null) return;
    widget.vibrationService.lightImpact();
    try {
      if (owner) {
        await widget.groupService.deleteGroup(
          groupId: row.group.id,
          ownerUid: uid,
        );
      } else {
        await widget.groupService.leaveGroup(
          groupId: row.group.id,
          uid: uid,
        );
      }
      if (mounted) await _load();
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (!mounted) return;
      final gone = owner
          ? await _groupPlanIsGone(row.group.id)
          : await _groupMembershipIsGone(row.group.id, uid);
      if (mounted && gone) {
        await _load();
        return;
      }
      if (mounted) {
        _showSnack(owner
            ? context.l10n.plansHubDeleteGroupFailed(row.group.name)
            : context.l10n.plansHubLeaveGroupFailed(row.group.name));
      }
    }
  }

  /// Confirms deletion on the server before reporting that it failed.
  Future<bool> _personalPlanIsGone(String uid, String planId) async {
    try {
      final doc = await widget.firestore
          .collection('users')
          .doc(uid)
          .collection('plan_progress')
          .doc(planId)
          .get(const GetOptions(source: Source.server));
      return !doc.exists;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _groupPlanIsGone(String groupId) async {
    try {
      final doc = await widget.firestore
          .collection('groups')
          .doc(groupId)
          .get(const GetOptions(source: Source.server));
      return !doc.exists || doc.data()?['deletedAt'] != null;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _groupMembershipIsGone(String groupId, String uid) async {
    try {
      final doc = await widget.firestore
          .collection('groups')
          .doc(groupId)
          .collection('members')
          .doc(uid)
          .get(const GetOptions(source: Source.server));
      return !doc.exists;
    } catch (_) {
      return false;
    }
  }

  /// Owner or member, decided as on the Edit group page.
  bool _isOwner(ActiveGroupReading row) =>
      widget.auth.currentUser?.uid == row.group.ownerUid;

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  void _continuePlan(ActivePersonalReading row) {
    widget.vibrationService.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlanDetailPage(
          plan: row.plan,
          firestore: widget.firestore,
          auth: widget.auth,
          initialProgress: row.progress,
          vibrationService: widget.vibrationService,
        ),
      ),
    );
  }

  void _manageGroup(ActiveGroupReading row) {
    widget.vibrationService.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GroupMembersPage(
          group: row.group,
          groupService: widget.groupService,
          nudgeService: NudgeService(firestore: widget.firestore),
          auth: widget.auth,
          vibrationService: widget.vibrationService,
        ),
      ),
    );
  }

  void _reviewGroup(ActiveGroupReading row) {
    widget.vibrationService.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlanDetailPage(
          group: row.group,
          groupService: widget.groupService,
          auth: widget.auth,
          vibrationService: widget.vibrationService,
          initialSchedule: row.schedule,
          isMember: true,
        ),
      ),
    );
  }

  Future<void> _enroll({
    PlanType? type,
    List<String>? books,
    int? lengthDays,
  }) async {
    widget.vibrationService.lightImpact();

    // One creation flow, no modal fork (#809): what to read and over how
    // long come first, who is reading is a field inside the form. The create
    // page replaces itself with a detail page on success (pushReplacement),
    // so the push future can't reliably report whether a plan was created.
    // Reload on return so a newly created plan/group always shows in the
    // hub; the occasional wasted reload on cancel is cheap.
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreatePlanPage(
          firestore: widget.firestore,
          auth: widget.auth,
          vibrationService: widget.vibrationService,
          groupService: widget.groupService,
          initialType: type,
          initialBooks: books,
          initialLengthDays: lengthDays,
        ),
      ),
    );
    if (mounted) await _load();
  }

  // ---- Build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final personalActive =
        _personal.where((r) => r.state != PlanLifecycle.complete).toList();
    final groupActive =
        _groups.where((r) => r.state != PlanLifecycle.complete).toList();
    final totalActive = personalActive.length + groupActive.length;

    if (!_loading && totalActive == 0) {
      return Breakpoints.web ? _webEmptyState(context) : _emptyState(context);
    }
    if (Breakpoints.web) {
      return _webPlans(context, personalActive, groupActive);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.hPadding, AppSpacing.gap4, AppSpacing.hPadding, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SkeletonLoader(
            loading: _loading,
            minTime: const Duration(milliseconds: 1000),
            skeleton: const PlansHubSkeleton(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpacing.gap16),
                if (personalActive.isNotEmpty) ...[
                  _sectionHeading(context,
                      title: context.l10n.plansHubOnYourOwn),
                  for (final row in personalActive) _personalCard(context, row),
                ],
                if (groupActive.isNotEmpty) ...[
                  SizedBox(
                      height: personalActive.isNotEmpty ? AppSpacing.gap16 : 0),
                  _sectionHeading(context,
                      title: context.l10n.plansHubTogether),
                  for (final row in groupActive) _groupCard(context, row),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.gap20),
        ],
      ),
    );
  }

  /// The website's plans: "On your own" beside "Together", stacked where that
  /// is too tight.
  Widget _webPlans(
    BuildContext context,
    List<ActivePersonalReading> personal,
    List<ActiveGroupReading> groups,
  ) {
    final sideBySide = webSideBySide(context);
    final sections = [
      if (personal.isNotEmpty)
        (
          context.l10n.plansHubOnYourOwn,
          [for (final row in personal) _personalCard(context, row)],
        ),
      if (groups.isNotEmpty)
        (
          context.l10n.plansHubTogether,
          [for (final row in groups) _groupCard(context, row)],
        ),
    ];

    final Widget content;
    if (!sideBySide || sections.length < 2) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (title, cards)) in sections.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.gap20),
            WebSectionLabel(title),
            WebGrid(
              columns: sideBySide && cards.length > 1 ? 2 : 1,
              gap: AppSpacing.gap20,
              children: cards,
            ),
          ],
        ],
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: AppSpacing.gap20,
            children: [
              for (final (title, _) in sections)
                Expanded(child: WebSectionLabel(title)),
            ],
          ),
          // The first plan of each kind lines up; any others follow below.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.gap20,
              children: [
                for (final (_, cards) in sections)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.gap20,
                      children: [
                        for (final (i, card) in cards.indexed)
                          if (cards.length == 1)
                            Expanded(child: card)
                          else
                            KeyedSubtree(key: ValueKey(i), child: card),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return SkeletonLoader(
      loading: _loading,
      minTime: const Duration(milliseconds: 1000),
      skeleton: const PlansHubSkeleton(),
      child: content,
    );
  }

  /// No plan yet, on the website: an invitation, then a few places to begin.
  Widget _webEmptyState(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final phone = Breakpoints.of(context) == ScreenSize.phone;
    final starts = [
      (
        l10n.webStartWholeBible,
        l10n.webStartWholeBibleDetail,
        PlanType.sequential,
        null,
        365,
      ),
      (
        l10n.readThroughCardNewTestament,
        l10n.webStartNewTestamentDetail,
        PlanType.ntOnly,
        null,
        90,
      ),
      (
        l10n.webStartGospels,
        l10n.webStartGospelsDetail,
        null,
        const ['Matthew', 'Mark', 'Luke', 'John'],
        30,
      ),
      (
        l10n.webStartPsalms,
        l10n.webStartPsalmsDetail,
        null,
        const ['Psalm'],
        60,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WebCard(
          color: theme.colorScheme.primaryContainer,
          padding: phone
              ? const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gap20,
                  vertical: AppSpacing.gap32,
                )
              : const EdgeInsets.all(AppSpacing.gap40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.plansHubEmptyTitle,
                style: webSerif(context, phone ? 30 : 40, height: 1.15),
              ),
              const SizedBox(height: AppSpacing.gap8),
              Text(
                l10n.plansHubEmptyBody,
                style: theme.textTheme.bodyLarge?.copyWith(fontSize: 16),
              ),
              const SizedBox(height: AppSpacing.gap24),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 280),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: webButton(54),
                    onPressed: _enroll,
                    child: Text(l10n.journeyNewPlan),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.gap20),
        WebSectionLabel(l10n.webStartTitle),
        WebCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, (title, detail, type, books, days))
                  in starts.indexed)
                WebLinkRow(
                  title: title,
                  subtitle: detail,
                  divider: i < starts.length - 1,
                  onTap: () =>
                      _enroll(type: type, books: books, lengthDays: days),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Matches Today's "Today’s reading" label: a quiet titleSmall in a
  /// 44px row.
  Widget _sectionHeading(BuildContext context, {required String title}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap4),
      child: SizedBox(
        height: 44,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Widget _personalCard(BuildContext context, ActivePersonalReading row) {
    final pinned = _pinnedReadingId == row.pinKey;
    return _PlanCardShell(
      pinned: pinned,
      top: [
        _cardTitleRow(
          context,
          title: row.plan.title,
          subtitle: row.plan.description,
          state: row.state,
        ),
        if (pinned) _primaryOnHomeTag(context),
      ],
      bottom: [
        _progressBlock(context, row.status),
        const SizedBox(height: AppSpacing.gap12),
        CatchUpStatusRow(
          status: row.status,
          onTrackLabel: context.l10n.plansHubOnTrack,
          onTap: () => _continuePlan(row),
        ),
        const SizedBox(height: AppSpacing.gap12),
        Row(
          children: [
            Expanded(
              child: _primaryAction(
                context,
                icon: Icons.chevron_right,
                label: context.l10n.plansHubContinue,
                onTap: () => _continuePlan(row),
              ),
            ),
            const SizedBox(width: AppSpacing.gap8),
            _pinButton(
              context,
              pinned: pinned,
              onTap: () {
                _togglePin(row.pinKey);
              },
            ),
            const SizedBox(width: AppSpacing.gap8),
            _moreMenu(
              context,
              title: row.plan.title,
              items: [
                if (Breakpoints.web)
                  _viewScheduleItem(context, () => _continuePlan(row)),
                (
                  Icons.speed_outlined,
                  context.l10n.plansHubAdjustPace,
                  () => _adjustPersonalPace(row),
                ),
                (
                  Icons.edit_outlined,
                  context.l10n.plansHubEditPlan,
                  () => _editPlan(row),
                ),
                if (Breakpoints.web) _pinItem(context, row.pinKey),
              ],
              destructive: (
                Icons.delete_outline,
                context.l10n.plansHubDeletePlan,
                () => _confirmDeletePersonalPlan(row),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _groupCard(BuildContext context, ActiveGroupReading row) {
    final pinned = _pinnedReadingId == row.pinKey;
    final colorScheme = Theme.of(context).colorScheme;
    final members = row.group.memberCount;
    return _PlanCardShell(
      pinned: pinned,
      top: [
        _cardTitleRow(
          context,
          title: row.group.name,
          subtitle: context.l10n.plansHubReadingTogether(members),
          state: row.state,
        ),
        if (pinned) _primaryOnHomeTag(context),
        if (row.readers.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.gap12),
          Row(
            children: [
              MemberPresenceStack(members: row.readers, size: 26, max: 4),
              const SizedBox(width: AppSpacing.gap12),
              Expanded(
                child: Text(
                  _groupPresenceText(context.l10n, row.readers),
                  maxLines: Breakpoints.web ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            ],
          ),
        ],
      ],
      bottom: [
        _progressBlock(context, row.status),
        const SizedBox(height: AppSpacing.gap12),
        CatchUpStatusRow(
          status: row.status,
          onTrackLabel: context.l10n.plansHubInStepWithGroup,
          onTap: () => _reviewGroup(row),
        ),
        const SizedBox(height: AppSpacing.gap12),
        Row(
          children: [
            Expanded(
              child: _primaryAction(
                context,
                icon: Icons.chevron_right,
                label: context.l10n.plansHubContinue,
                onTap: () => _reviewGroup(row),
              ),
            ),
            const SizedBox(width: AppSpacing.gap8),
            _pinButton(
              context,
              pinned: pinned,
              onTap: () {
                _togglePin(row.pinKey);
              },
            ),
            const SizedBox(width: AppSpacing.gap8),
            _moreMenu(
              context,
              title: row.group.name,
              items: [
                if (Breakpoints.web)
                  _viewScheduleItem(context, () => _reviewGroup(row)),
                if (_isOwner(row))
                  (
                    Icons.speed_outlined,
                    context.l10n.plansHubAdjustPace,
                    () => _adjustSharedPace(row),
                  ),
                if (Breakpoints.web) _pinItem(context, row.pinKey),
                (
                  Icons.settings_outlined,
                  context.l10n.plansHubMembersAndInvites,
                  () => _manageGroup(row),
                ),
              ],
              destructive: (
                Icons.delete_outline,
                _isOwner(row)
                    ? context.l10n.plansHubDeletePlan
                    : context.l10n.plansHubLeavePlan,
                () => _confirmRemoveGroup(row),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _cardTitleRow(
    BuildContext context, {
    required String title,
    required String subtitle,
    required PlanLifecycle state,
  }) {
    final theme = Theme.of(context);
    final badge = _stateBadge(context, state);
    final colorScheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  letterSpacing: -0.2,
                  fontSize: Breakpoints.web ? 22 : null,
                ),
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.gap4),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (badge != null) ...[
          const SizedBox(width: AppSpacing.gap12),
          badge,
        ],
      ],
    );
  }

  Widget _primaryOnHomeTag(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.gap8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.push_pin,
              size: AppSpacing.iconSm, color: colorScheme.primary),
          const SizedBox(width: AppSpacing.gap4),
          Text(
            context.l10n.plansHubPrimaryOnHome,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colorScheme.primary,
                ),
          ),
        ],
      ),
    );
  }

  Widget _progressBlock(BuildContext context, CatchUpStatus status) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = status.total;
    final done = status.doneCount;
    final pct = total > 0 ? done / total : 0.0;
    final labels = [
      Text(
        context.l10n.plansHubPercentComplete((pct * 100).round()),
        style: theme.textTheme.labelMedium?.copyWith(
          color: colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
      Text(
        context.l10n.plansHubDoneOfTotal(done, total),
        style: theme.textTheme.labelMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    ];
    return Column(
      children: [
        const SizedBox(height: AppSpacing.gap16),
        // On the web the two may stack when the text is large.
        if (Breakpoints.web)
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpacing.gap8,
              children: labels,
            ),
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: labels,
          ),
        const SizedBox(height: AppSpacing.gap8),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.rSmall),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 7,
            backgroundColor: colorScheme.surfaceContainerHighest,
            color: colorScheme.primary,
          ),
        ),
      ],
    );
  }

  Widget _enrollButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: FilledButton.icon(
        onPressed: _enroll,
        icon: const Icon(Icons.add, size: 20),
        label: Text(context.l10n.plansHubEnroll),
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(AppSpacing.gap24, 48, AppSpacing.gap24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.menu_book_outlined,
            size: 56,
            color: colorScheme.outline,
          ),
          const SizedBox(height: AppSpacing.gap16),
          Text(
            context.l10n.plansHubEmptyTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: AppSpacing.gap6),
          Text(
            context.l10n.plansHubEmptyBody,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.gap24),
          _enrollButton(context),
        ],
      ),
    );
  }

  // ---- Small action widgets ----------------------------------------------

  Widget _primaryAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    if (Breakpoints.web) {
      return FilledButton.tonal(
        style: webButton(48),
        onPressed: onTap,
        child: Text(label),
      );
    }
    return SizedBox(
      height: 46,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label),
      ),
    );
  }

  Widget _pinButton(
    BuildContext context, {
    required bool pinned,
    required VoidCallback onTap,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return _squareButton(
      onTap: onTap,
      tooltip: pinned ? context.l10n.plansHubUnpin : context.l10n.plansHubPin,
      background: pinned
          ? AppColors.of(context).primarySoft
          : Breakpoints.web
              ? Colors.transparent
              : colorScheme.surfaceContainerHighest,
      borderColor: pinned
          ? AppColors.of(context).primaryLine
          : AppColors.of(context).border,
      child: Icon(
        pinned ? Icons.push_pin : Icons.push_pin_outlined,
        size: 18,
        color: pinned ? colorScheme.primary : colorScheme.onSurfaceVariant,
      ),
    );
  }

  (IconData, String, VoidCallback) _viewScheduleItem(
    BuildContext context,
    VoidCallback onTap,
  ) =>
      (Icons.calendar_today_outlined, context.l10n.webViewSchedule, onTap);

  (IconData, String, VoidCallback) _pinItem(
    BuildContext context,
    String pinKey,
  ) =>
      (
        Icons.push_pin_outlined,
        _pinnedReadingId == pinKey
            ? context.l10n.plansHubUnpin
            : context.l10n.plansHubPin,
        () => _togglePin(pinKey),
      );

  /// The website's plan menu: the plan's name over a list of actions.
  Future<void> _openWebMenu(
    String title,
    List<(IconData, String, VoidCallback)> items,
    (IconData, String, VoidCallback)? destructive,
  ) async {
    final rows = [...items, if (destructive != null) destructive];
    final action = await showWebDialog<VoidCallback>(
      context: context,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: webSerif(context, 26))),
              IconButton(
                onPressed: () => Navigator.pop(context),
                tooltip: context.l10n.webClose,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.gap8),
          for (final (i, (_, label, action)) in rows.indexed)
            WebLinkRow(
              title: label,
              minHeight: 56,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.gap8),
              danger: destructive != null && i == rows.length - 1,
              divider: i < rows.length - 1,
              onTap: () => Navigator.pop(context, action),
            ),
        ],
      ),
    );
    if (mounted) action?.call();
  }

  /// Overflow for the occasional per-card actions, so the primary button
  /// keeps its width at large text sizes.
  Widget _moreMenu(
    BuildContext context, {
    required String title,
    required List<(IconData, String, VoidCallback)> items,
    (IconData, String, VoidCallback)? destructive,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    if (Breakpoints.web) {
      return _squareButton(
        onTap: () => _openWebMenu(title, items, destructive),
        tooltip: context.l10n.plansHubMoreActions,
        background: Colors.transparent,
        borderColor: AppColors.of(context).border,
        child: Icon(
          Icons.more_horiz,
          size: AppSpacing.iconMd,
          color: colorScheme.onSurfaceVariant,
        ),
      );
    }
    return PopupMenuButton<VoidCallback>(
      tooltip: context.l10n.plansHubMoreActions,
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        for (final (icon, label, action) in items)
          PopupMenuItem<VoidCallback>(
            value: action,
            child: Row(
              children: [
                Icon(icon, size: 20, color: colorScheme.onSurfaceVariant),
                const SizedBox(width: AppSpacing.gap12),
                Flexible(child: Text(label)),
              ],
            ),
          ),
        if (destructive case (final icon, final label, final action)) ...[
          const PopupMenuDivider(),
          PopupMenuItem<VoidCallback>(
            value: action,
            child: Row(
              children: [
                Icon(icon, size: 20, color: colorScheme.error),
                const SizedBox(width: AppSpacing.gap12),
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(color: colorScheme.error),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
      child: SizedBox(
        width: 46,
        height: 46,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(AppSpacing.rInset),
            border: Border.all(color: AppColors.of(context).border),
          ),
          child: Icon(
            Icons.more_horiz,
            size: 20,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _squareButton({
    required VoidCallback onTap,
    required Color background,
    required Color borderColor,
    required Widget child,
    String? tooltip,
  }) {
    final size = Breakpoints.web ? 48.0 : 46.0;
    final button = SizedBox(
      width: size,
      height: size,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.rInset),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: Breakpoints.web
            ? FocusRingInkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(AppSpacing.rInset),
                child: Center(child: child),
              )
            : InkWell(
                onTap: onTap,
                child: Center(child: child),
              ),
      ),
    );
    if (Breakpoints.web) {
      // One named button for screen readers; the tooltip is for the mouse.
      return Semantics(
        button: true,
        label: tooltip,
        child: Tooltip(
          message: tooltip ?? '',
          excludeFromSemantics: true,
          child: button,
        ),
      );
    }
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }

  /// Only states the catch-up row beneath does not already say get a badge —
  /// "behind" and "on track" are left to that row.
  Widget? _stateBadge(BuildContext context, PlanLifecycle state) {
    final colorScheme = Theme.of(context).colorScheme;
    late final String label;
    late final Color color;
    switch (state) {
      case PlanLifecycle.due:
        label = context.l10n.plansHubDueToday;
        color = colorScheme.primary;
        break;
      case PlanLifecycle.wrapup:
        label = context.l10n.plansHubEnded;
        color = colorScheme.tertiary;
        break;
      case PlanLifecycle.behind:
      case PlanLifecycle.complete:
      case PlanLifecycle.ontrack:
        return null;
    }
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gap8, vertical: AppSpacing.gap4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSpacing.rPill),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              letterSpacing: 0.2,
            ),
      ),
    );
  }

  String _groupPresenceText(
    AppLocalizations l10n,
    List<GroupMemberProgressData> readers,
  ) {
    if (readers.isEmpty) return l10n.plansHubNoOneRead;
    final names = readers.take(2).map((r) => r.name.split(' ').first).toList();
    final more = readers.length - names.length;
    if (names.length == 1) return l10n.plansHubPresenceOne(names[0]);
    if (more <= 0) return l10n.plansHubPresenceTwo(names[0], names[1]);
    return l10n.plansHubPresenceMore(names[0], names[1], more);
  }
}

/// Rounded card chrome shared by personal and Shared plan cards, highlighted
/// when the plan is pinned as the Home primary.
class _PlanCardShell extends StatelessWidget {
  final bool pinned;

  /// The plan's name and tags.
  final List<Widget> top;

  /// Its progress and buttons. On the web cards side by side are equally
  /// tall and this part keeps to the bottom.
  final List<Widget> bottom;
  const _PlanCardShell({
    required this.pinned,
    required this.top,
    required this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      margin: Breakpoints.web
          ? EdgeInsets.zero
          : const EdgeInsets.only(bottom: AppSpacing.gap12),
      padding: const EdgeInsets.all(AppSpacing.gap20),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
        border: Border.all(
          color: pinned
              ? AppColors.of(context).primaryLine
              : AppColors.of(context).border,
        ),
      ),
      child: Breakpoints.web
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: top,
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: bottom,
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [...top, ...bottom],
            ),
    );
  }
}
