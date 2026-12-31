import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/group_service.dart';
import '../services/reading_plan_service.dart';
import '../services/user_preferences_service.dart';

import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import '../widgets/journey/consistency_card.dart';
import '../widgets/journey/library_card.dart';
import '../widgets/journey/plans_hub.dart';
import '../widgets/journey/read_through_card.dart';
import '../widgets/journey/rhythm_card.dart';
import '../services/vibration_service.dart';
import '../services/reading_status_service.dart';
import '../widgets/app_header.dart';
import '../widgets/web_page_parts.dart';
import 'create_plan_page.dart';

class JourneyPage extends StatefulWidget {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final VibrationService vibrationService;
  final DateTime Function() dateProvider;

  const JourneyPage({
    super.key,
    required this.auth,
    required this.firestore,
    required this.vibrationService,
    required this.dateProvider,
  });

  @override
  State<JourneyPage> createState() => _JourneyPageState();
}

class _JourneyPageState extends State<JourneyPage>
    with AutomaticKeepAliveClientMixin {
  bool _isLoading = true;
  bool _streakLoaded = false;
  Set<DateTime>? _readDates;
  int _streak = 0;

  /// Whether the reader has no active plan, as the hub last found it. Only
  /// the website's layout depends on it.
  bool _noPlans = false;

  late final ReadingStatusService _statusService;
  StreamSubscription<Set<DateTime>>? _readDatesSub;
  StreamSubscription<int>? _streakSub;

  /// Reloads the plans hub; called together with the tab's own data refresh.
  final GlobalKey<PlansHubState> _hubKey = GlobalKey<PlansHubState>();

  /// Keep the website's sections alive while its columns rearrange.
  final _consistencyKey = GlobalKey();
  final _rhythmKey = GlobalKey();
  final _readThroughsKey = GlobalKey();
  final _libraryKey = GlobalKey();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _statusService = ReadingStatusService(
      firestore: widget.firestore,
      auth: widget.auth,
      dateProvider: widget.dateProvider,
    );
    _subscribeReadDates();
    _subscribeStreak();
  }

  void _subscribeReadDates() {
    final user = widget.auth.currentUser;
    if (user == null) {
      _isLoading = false;
      return;
    }
    final now = widget.dateProvider();
    // "This month" is the calendar month to date, counted from the same
    // source as the ConsistencyCalendar (reading docs plus Group feed
    // entries); the reading-doc stream only signals when to recount.
    final daysThisMonth = now.day;
    _readDatesSub?.cancel();
    _readDatesSub = _statusService
        .watchReadDatesForRange(user.uid, daysThisMonth, referenceDate: now)
        .asyncMap((_) => _readDatesThisMonth(user.uid, now))
        .listen(
      (dates) {
        if (mounted) {
          setState(() {
            _readDates = dates;
            _isLoading = false;
          });
        }
      },
      onError: (Object e, StackTrace st) {
        debugPrint('Error watching Journey data: $e');
        if (mounted) setState(() => _isLoading = false);
      },
    );
  }

  void _subscribeStreak() {
    final user = widget.auth.currentUser;
    if (user == null) {
      _streakLoaded = true;
      return;
    }
    _streakSub?.cancel();
    _streakSub = _statusService.watchStreak(user.uid).listen(
      (streak) {
        if (mounted) {
          setState(() {
            _streak = streak;
            _streakLoaded = true;
          });
        }
      },
      onError: (Object e, StackTrace st) {
        debugPrint('Error watching streak: $e');
        if (mounted) setState(() => _streakLoaded = true);
      },
    );
  }

  /// Days shown up from the 1st of [now]'s month through [now].
  Future<Set<DateTime>> _readDatesThisMonth(String uid, DateTime now) async {
    final statusMap = await _statusService.getReadStatusForRange(
      uid,
      now.day,
      referenceDate: now,
    );
    return statusMap.entries
        .where((e) => e.value)
        .map((e) => DateTime.parse(e.key))
        .toSet();
  }

  Future<void> _refresh() async {
    final user = widget.auth.currentUser;
    if (user == null) return;
    final now = widget.dateProvider();
    try {
      final readDates = await _readDatesThisMonth(user.uid, now);
      if (mounted) {
        setState(() {
          _readDates = readDates;
          _isLoading = false;
        });
      }
      await _hubKey.currentState?.reload();
    } catch (e) {
      debugPrint('Error refreshing Journey data: $e');
    }
  }

  /// The header's "New plan" action: the same creation flow as the plan list's
  /// enroll button, reloading the list on return.
  Future<void> _openNewPlan() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreatePlanPage(
          firestore: widget.firestore,
          auth: widget.auth,
          vibrationService: widget.vibrationService,
          groupService: GroupService(firestore: widget.firestore),
        ),
      ),
    );
    if (mounted) await _hubKey.currentState?.reload();
  }

  @override
  void dispose() {
    _readDatesSub?.cancel();
    _streakSub?.cancel();
    super.dispose();
  }

  /// Matches Today's "Today’s reading" label: a quiet titleSmall in a
  /// 44px row.
  Widget _sectionTitle(BuildContext context, String title) {
    if (Breakpoints.web) return WebSectionLabel(title);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.hPadding),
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

  Widget _header(BuildContext context) => AppHeader(
        auth: widget.auth,
        firestore: widget.firestore,
        vibrationService: widget.vibrationService,
        dateProvider: widget.dateProvider,
        eyebrow: context.l10n.journeyEyebrow,
        title: context.l10n.journeyTitle,
        action: AppHeaderAction(
          label: context.l10n.journeyNewPlan,
          onPressed: _openNewPlan,
        ),
      );

  Widget _plans(BuildContext context) => Column(
        key: const Key('path-plans'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlansHub(
            key: _hubKey,
            firestore: widget.firestore,
            auth: widget.auth,
            groupService: GroupService(
              firestore: widget.firestore,
            ),
            readingPlanService: ReadingPlanService(
              firestore: widget.firestore,
            ),
            userPreferencesService: UserPreferencesService(
              firestore: widget.firestore,
            ),
            vibrationService: widget.vibrationService,
            dateProvider: widget.dateProvider,
            onEmptyChanged: (empty) {
              if (_noPlans != empty) {
                setState(() => _noPlans = empty);
              }
            },
          ),
        ],
      );

  Widget _consistency(BuildContext context) => Column(
        key: const Key('path-consistency'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle(
            context,
            context.l10n.journeyConsistencySection,
          ),
          ConsistencyCard(
            firestore: widget.firestore,
            auth: widget.auth,
            loading: _isLoading || !_streakLoaded,
            streak: _streak,
            readDates: _readDates,
            now: widget.dateProvider(),
            showCalendar: !(Breakpoints.web && _noPlans),
          ),
        ],
      );

  Widget _rhythm(BuildContext context) => RhythmCard(
        key: _rhythmKey,
        title: _sectionTitle(context, context.l10n.journeyRhythmSection),
        firestore: widget.firestore,
        auth: widget.auth,
        loading: _isLoading,
        readDates: _readDates,
        now: widget.dateProvider(),
      );

  Widget _readThroughs(BuildContext context) => Column(
        key: const Key('path-read-throughs'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle(
            context,
            Breakpoints.web && _noPlans
                ? context.l10n.readThroughCardTitle
                : context.l10n.journeyReadThroughsSection,
          ),
          ReadThroughCard(
            firestore: widget.firestore,
            auth: widget.auth,
            compactWhenEmpty: Breakpoints.web && _noPlans,
            showLibraryRow: !Breakpoints.web ||
                _noPlans ||
                Breakpoints.of(context) == ScreenSize.phone,
          ),
        ],
      );

  /// The website's page: the header scrolls with everything else, and the
  /// sections sit side by side where there is room.
  Widget _webBody(BuildContext context) {
    final padding = Breakpoints.pagePadding(context);
    final size = Breakpoints.of(context);
    final plans = _plans(context);
    final consistency =
        KeyedSubtree(key: _consistencyKey, child: _consistency(context));
    final rhythm = _rhythm(context);
    final readThroughs =
        KeyedSubtree(key: _readThroughsKey, child: _readThroughs(context));
    final library = LibraryCard(
      key: _libraryKey,
      firestore: widget.firestore,
      auth: widget.auth,
    );

    final Widget content;
    if (_noPlans) {
      content = WebColumns(
        main: plans,
        side: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.gap20,
          children: [consistency, rhythm, readThroughs],
        ),
        sideWidth: 380,
      );
    } else {
      content = switch (size) {
        ScreenSize.phone => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.gap20,
            children: [plans, consistency, rhythm, readThroughs],
          ),
        ScreenSize.tablet => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.gap24,
            children: [
              plans,
              if (webSideBySide(context))
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.gap20,
                  children: [
                    Expanded(child: consistency),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSpacing.gap20,
                        children: [rhythm, readThroughs],
                      ),
                    ),
                  ],
                )
              else ...[consistency, rhythm, readThroughs],
              library,
            ],
          ),
        ScreenSize.laptop => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.gap32,
            children: [
              Expanded(
                flex: 9,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.gap24,
                  children: [plans, library],
                ),
              ),
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.gap20,
                  children: [consistency, rhythm, readThroughs],
                ),
              ),
            ],
          ),
      };
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Breakpoints.maxPageWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The header brings its own padding; the page adds the rest.
            Padding(
              padding: EdgeInsets.fromLTRB(
                padding.left - AppSpacing.hPadding,
                padding.top - AppSpacing.gap8,
                padding.right - AppSpacing.hPadding,
                0,
              ),
              child: _header(context),
            ),
            Padding(
              padding: padding.copyWith(top: 0),
              child: content,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colorScheme = Theme.of(context).colorScheme;

    if (Breakpoints.web) {
      return Scaffold(
        backgroundColor: colorScheme.surface,
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: webDensity(context, _webBody(context)),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            _header(context),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: AppSpacing.gap24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppSpacing.gap8),
                      // The unified plan list — solo and shared in one place
                      // — is the tab itself now (#808).
                      _plans(context),
                      const SizedBox(height: AppSpacing.gap32),
                      // The Showing-up record sits beneath the plan list,
                      // and renders even for a reader with no plans (#808).
                      _consistency(context),
                      const SizedBox(height: AppSpacing.gap32),
                      _rhythm(context),
                      const SizedBox(height: AppSpacing.gap32),
                      _readThroughs(context),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
