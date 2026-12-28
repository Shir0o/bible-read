import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';

import '../models/circle_member.dart';
import '../models/group.dart';
import '../models/read_through.dart';
import '../services/circle_service.dart';
import '../services/error_logger.dart';
import '../services/feed_service.dart';
import '../services/group_service.dart';
import '../services/group_streak_service.dart';
import '../services/nudge_service.dart';
import '../services/read_log_service.dart';
import '../services/reading_status_service.dart';
import '../services/vibration_service.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/app_header.dart';
import '../widgets/common_styles.dart';
import '../widgets/community/empty_group_state.dart';
import '../widgets/community/web_page.dart';
import '../widgets/group_streak_banner.dart';
import '../widgets/nudge_sheet.dart';
import '../widgets/skeleton.dart';
import '../widgets/skeleton_loader.dart';
import '../widgets/skeletons/list_rows_skeleton.dart';
import 'group_members_page.dart';
import 'share_code_page.dart';

String _readingLabel(BuildContext context, Group group) {
  final l10n = context.l10n;
  final books = group.planConfig?.books ?? const <String>[];
  if (books.isEmpty) return l10n.communityReadingPlanDefault;
  final first = context.bibleRef(books.first);
  if (books.length == 1) return l10n.communityReadingBook(first);
  return l10n.communityReadingBookMore(first, books.length - 1);
}

/// The Circle tab is the Feed: a status row of everyone the
/// reader shares a Group with (ringed when Shown up today; tap to Nudge),
/// above a seven-day Feed of updates readers can Amen. Group filter chips
/// narrow both. Group actions live behind the header's Invite slot.
class CommunityPage extends StatefulWidget {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final GroupService groupService;
  final CircleService circleService;
  final ReadingStatusService readingStatusService;
  final VibrationService vibrationService;
  final NudgeService? nudgeService;
  final FeedService? feedService;

  /// Tells an update's author someone said Amen (the `sendLikeNotification`
  /// callable). Null sends nothing.
  final Future<void> Function({
    required String ownerUid,
    required String likerName,
  })? onSendLikeNotification;

  final DateTime Function() dateProvider;

  CommunityPage({
    super.key,
    required this.auth,
    required this.firestore,
    required this.groupService,
    CircleService? circleService,
    required this.readingStatusService,
    required this.vibrationService,
    this.nudgeService,
    this.feedService,
    this.onSendLikeNotification,
    required this.dateProvider,
  }) : circleService = circleService ?? groupService.circleService;

  @override
  State<CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends State<CommunityPage>
    with AutomaticKeepAliveClientMixin {
  /// The Group the filter chips narrow to, or null for the whole Circle.
  String? _filterGroupId;

  String? _groupsUid;
  Stream<List<Group>>? _groupsStream;
  String? _circleUid;
  Stream<List<CircleMember>>? _circleStream;

  late final NudgeService _nudgeService =
      widget.nudgeService ?? NudgeService(firestore: widget.firestore);

  late final GroupStreakService _groupStreakService =
      GroupStreakService(firestore: widget.firestore);

  @override
  bool get wantKeepAlive => true;

  Stream<List<Group>> _groupsFor(String uid) {
    if (_groupsUid != uid || _groupsStream == null) {
      _groupsUid = uid;
      _groupsStream = widget.groupService.groupsForUser(uid);
    }
    return _groupsStream!;
  }

  /// One Circle subscription for the page: it decides the empty state and
  /// feeds the status row and Feed below.
  Stream<List<CircleMember>> _circleFor(String uid) {
    if (_circleUid != uid || _circleStream == null) {
      _circleUid = uid;
      _circleStream = widget.circleService.watchCircleMembers(uid);
    }
    return _circleStream!;
  }

  void _openInvite(List<Group> groups) {
    showAppSheet<void>(
      context: context,
      builder: (sheetContext) => _InviteSheet(
        groups: groups,
        onSelected: (action) {
          Navigator.of(sheetContext).pop();
          action(context);
        },
        auth: widget.auth,
        firestore: widget.firestore,
        groupService: widget.groupService,
        nudgeService: _nudgeService,
        vibrationService: widget.vibrationService,
        dateProvider: widget.dateProvider,
      ),
    );
  }

  /// The website's Invite page: [first]'s code, with the other ways into a
  /// group and the reader's Groups beside it.
  void _openInvitePage(Group first, List<Group> groups) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ShareCodePage(
        group: first,
        groups: groups,
        groupService: widget.groupService,
        vibrationService: widget.vibrationService,
        side: (context) => _InviteAside(
          groups: groups,
          auth: widget.auth,
          firestore: widget.firestore,
          groupService: widget.groupService,
          nudgeService: _nudgeService,
          vibrationService: widget.vibrationService,
          dateProvider: widget.dateProvider,
        ),
      ),
    ));
  }

  Future<void> _refresh() async {
    if (mounted) setState(() {});
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final user = widget.auth.currentUser;
    final colorScheme = Theme.of(context).colorScheme;

    if (user == null) return const SizedBox.shrink();

    final page = Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: StreamBuilder<List<Group>>(
          stream: _groupsFor(user.uid),
          builder: (context, groupsSnap) {
            final groups = groupsSnap.data;
            return StreamBuilder<List<CircleMember>>(
              stream: _circleFor(user.uid),
              builder: (context, circleSnap) {
                if (_filterGroupId != null &&
                    !(groups ?? const <Group>[])
                        .any((g) => g.id == _filterGroupId)) {
                  _filterGroupId = null;
                }
                final selected = _filterGroupId == null
                    ? null
                    : groups!.firstWhere((g) => g.id == _filterGroupId);

                final noGroups = groups != null && groups.isEmpty;
                final slivers = <Widget>[
                  SliverToBoxAdapter(
                    child: AppHeader(
                      auth: widget.auth,
                      firestore: widget.firestore,
                      vibrationService: widget.vibrationService,
                      dateProvider: widget.dateProvider,
                      eyebrow: selected?.name ?? context.l10n.communityEyebrow,
                      title: context.l10n.communityTitle,
                      // The website's empty Circle already offers every
                      // way in.
                      action: Breakpoints.web && noGroups
                          ? null
                          : AppHeaderAction(
                              label: context.l10n.communityInviteAction,
                              onPressed: () {
                                if (Breakpoints.web &&
                                    groups != null &&
                                    groups.isNotEmpty) {
                                  _openInvitePage(
                                    selected ?? groups.first,
                                    groups,
                                  );
                                } else {
                                  _openInvite(groups ?? const <Group>[]);
                                }
                              },
                            ),
                    ),
                  ),
                  // The website's wider layouts leave more air here.
                  if (Breakpoints.web &&
                      Breakpoints.of(context) != ScreenSize.phone)
                    const SliverToBoxAdapter(
                        child: SizedBox(height: AppSpacing.gap8)),
                  if (noGroups) ...[
                    const SliverToBoxAdapter(
                        child: SizedBox(height: AppSpacing.gap8)),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: AppSpacing.horizontal,
                        child: EmptyGroupState(
                          auth: widget.auth,
                          firestore: widget.firestore,
                          groupService: widget.groupService,
                          vibrationService: widget.vibrationService,
                        ),
                      ),
                    ),
                  ] else
                    SliverToBoxAdapter(
                      child: _CircleFeed(
                        groups: groups,
                        circle: circleSnap.data,
                        selectedGroupId: _filterGroupId,
                        onSelectGroup: (id) => setState(() {
                          _filterGroupId = id;
                        }),
                        auth: widget.auth,
                        feedService: widget.feedService ??
                            FeedService(firestore: widget.firestore),
                        groupStreakService: _groupStreakService,
                        nudgeService: _nudgeService,
                        vibrationService: widget.vibrationService,
                        onSendLikeNotification: widget.onSendLikeNotification,
                        dateProvider: widget.dateProvider,
                      ),
                    ),
                ];

                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: Breakpoints.web
                      ? _webScrollView(slivers)
                      : CustomScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          slivers: slivers,
                        ),
                );
              },
            );
          },
        ),
      ),
    );
    return Breakpoints.web ? WebControls(child: page) : page;
  }

  /// The page within the website's margins and widest column. The header and
  /// the sections bring [AppSpacing.hPadding] of their own.
  Widget _webScrollView(List<Widget> slivers) => LayoutBuilder(
        builder: (context, constraints) {
          final padding = Breakpoints.pagePadding(context);
          final side = math.max(
                0.0,
                (constraints.maxWidth - Breakpoints.maxPageWidth) / 2,
              ) +
              padding.left -
              AppSpacing.hPadding;
          return CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  side,
                  padding.top - AppSpacing.gap8,
                  side,
                  padding.bottom - AppSpacing.gap32,
                ),
                sliver: SliverMainAxisGroup(slivers: slivers),
              ),
            ],
          );
        },
      );
}

/// "Everyone" chip plus one chip per Group; selecting
/// narrows the status row and the Feed.
class _GroupFilterChips extends StatelessWidget {
  final List<Group> groups;
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  const _GroupFilterChips({
    required this.groups,
    required this.selectedId,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final colors = AppColors.of(context);

    Widget buildChip({
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return Padding(
        padding: const EdgeInsets.only(right: AppSpacing.gap8),
        child: FilterChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          padding: EdgeInsets.zero,
          labelPadding:
              const EdgeInsets.symmetric(horizontal: AppSpacing.gap12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.rChip),
          ),
          side: BorderSide(
            color: selected ? colors.primaryLine : colors.border,
          ),
          selectedColor: colors.primarySoft,
          backgroundColor: Colors.transparent,
          labelStyle: theme.textTheme.labelMedium?.copyWith(
            color:
                selected ? colorScheme.primary : colorScheme.onSurfaceVariant,
          ),
          onSelected: (_) => onTap(),
        ),
      );
    }

    if (Breakpoints.web) {
      return Padding(
        padding: AppSpacing.horizontal,
        child: Wrap(
          spacing: AppSpacing.gap8,
          runSpacing: AppSpacing.gap8,
          children: [
            WebChip(
              label: context.l10n.communityFilterEveryone,
              selected: selectedId == null,
              onTap: () => onSelected(null),
            ),
            for (final group in groups)
              WebChip(
                label: group.name,
                selected: selectedId == group.id,
                onTap: () => onSelected(group.id),
              ),
          ],
        ),
      );
    }

    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: AppSpacing.horizontal,
        children: [
          buildChip(
            label: context.l10n.communityFilterEveryone,
            selected: selectedId == null,
            onTap: () => onSelected(null),
          ),
          for (final group in groups)
            buildChip(
              label: group.name,
              selected: selectedId == group.id,
              onTap: () => onSelected(group.id),
            ),
        ],
      ),
    );
  }
}

/// Chips, status row and Feed. Subscribes once across all the reader's
/// Groups and narrows locally, so switching chips is instant. [groups] and
/// [circle] are null while still loading.
class _CircleFeed extends StatefulWidget {
  final List<Group>? groups;
  final List<CircleMember>? circle;
  final String? selectedGroupId;
  final ValueChanged<String?> onSelectGroup;
  final FirebaseAuth auth;
  final FeedService feedService;
  final GroupStreakService groupStreakService;
  final NudgeService nudgeService;
  final VibrationService vibrationService;
  final Future<void> Function({
    required String ownerUid,
    required String likerName,
  })? onSendLikeNotification;
  final DateTime Function() dateProvider;

  const _CircleFeed({
    required this.groups,
    required this.circle,
    required this.selectedGroupId,
    required this.onSelectGroup,
    required this.auth,
    required this.feedService,
    required this.groupStreakService,
    required this.nudgeService,
    required this.vibrationService,
    required this.onSendLikeNotification,
    required this.dateProvider,
  });

  @override
  State<_CircleFeed> createState() => _CircleFeedState();
}

class _CircleFeedState extends State<_CircleFeed> {
  String _sourceKey = '';
  Stream<FeedSource>? _feed;

  /// Optimistic Amen state by update key; dropped once the source agrees.
  final Map<String, bool> _amenOverrides = {};

  /// Who was nudged from here, for the website's list of people.
  final Set<String> _nudged = {};

  void _ensureFeed(
    List<Group> groups,
    String uid,
  ) {
    final groupIds = groups.map((g) => g.id).toList()..sort();
    final key = '$uid|${groupIds.join(',')}';
    if (key == _sourceKey) return;
    _sourceKey = key;
    _feed = widget.feedService.watch(
      groupIds,
      today: widget.dateProvider(),
    );
  }

  String get _myFirstName =>
      (widget.auth.currentUser?.displayName ?? '').trim().split(' ').first;

  bool _amened(FeedUpdate u, String myUid) =>
      _amenOverrides[u.key] ?? u.likerUids.contains(myUid);

  Future<void> _toggleAmen(FeedUpdate update) async {
    final user = widget.auth.currentUser;
    if (user == null || update.targets.isEmpty) return;
    final was = _amened(update, user.uid);
    widget.vibrationService.lightImpact();
    setState(() => _amenOverrides[update.key] = !was);
    final name = _myFirstName.isEmpty ? 'Someone' : _myFirstName;
    try {
      await widget.feedService.setAmen(
        targets: update.targets,
        uid: user.uid,
        name: name,
        amen: !was,
      );
    } catch (e, st) {
      unawaited(ErrorLogger.log(e, st));
      if (!mounted) return;
      setState(() => _amenOverrides.remove(update.key));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(was
            ? context.l10n.communityAmenRemoveError
            : context.l10n.communityAmenSendError),
      ));
      return;
    }
    if (was) return;
    final send = widget.onSendLikeNotification;
    if (send == null) return;
    for (final owner in {for (final t in update.targets) t.uid}) {
      if (owner == user.uid) continue;
      try {
        await send(ownerUid: owner, likerName: name);
      } catch (e, st) {
        // The Amen itself landed; a missed notification is not a rollback.
        unawaited(ErrorLogger.log(e, st));
      }
    }
  }

  void _nudge(_StatusPerson person) {
    final user = widget.auth.currentUser;
    if (user == null) return;
    showNudgeSheet(
      context,
      person: NudgePerson(name: person.name, photoUrl: person.photoUrl),
      vibrationService: widget.vibrationService,
      onSend: (_) async {
        final result = await widget.nudgeService.nudgeMember(
          currentUid: user.uid,
          memberUid: person.uid,
          currentName: _myFirstName.isEmpty ? 'Someone' : _myFirstName,
        );
        // Sent or already sent today: either way this one is done.
        if (mounted) setState(() => _nudged.add(person.uid));
        return result;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = widget.groups;
    final user = widget.auth.currentUser;
    final colors = AppColors.of(context);

    final circleData = widget.circle;
    if (groups != null && user != null) {
      _ensureFeed(groups, user.uid);
    }
    Group? selectedGroup;
    if (groups != null && widget.selectedGroupId != null) {
      for (final group in groups) {
        if (group.id == widget.selectedGroupId) {
          selectedGroup = group;
          break;
        }
      }
    }
    return StreamBuilder<FeedSource>(
      stream: _feed,
      builder: (context, feedSnap) {
        final loading = groups == null ||
            user == null ||
            circleData == null ||
            !feedSnap.hasData;

        final size = Breakpoints.web ? Breakpoints.of(context) : null;
        Widget statusRow = const SizedBox.shrink();
        Widget feed = const SizedBox.shrink();
        if (!loading) {
          final circle = circleData;
          final allGroupIds = groups.map((g) => g.id).toSet();
          final selectedGroupIds = widget.selectedGroupId != null
              ? {widget.selectedGroupId!}
              : allGroupIds;
          final today = widget.dateProvider();
          final groupNames = {for (final g in groups) g.id: g.name};
          final days = assembleFeed(
            source: feedSnap.data!,
            myUid: user.uid,
            myName: user.displayName,
            myPhotoUrl: user.photoURL,
            circle: circle,
            groupIds: selectedGroupIds,
            today: today,
            youName: context.l10n.communityYou,
            someoneName: context.l10n.feedServiceSomeone,
          );
          // Optimistic overrides retire once the source agrees.
          for (final day in days) {
            for (final u in day.updates) {
              if (_amenOverrides[u.key] == u.likerUids.contains(user.uid)) {
                _amenOverrides.remove(u.key);
              }
            }
          }
          final people = _statusPeople(
            source: feedSnap.data!,
            circle: circle,
            selectedGroupIds: selectedGroupIds,
            user: user,
            todayKey: ReadLogService.dateKeyFor(today),
          );
          statusRow = size == ScreenSize.laptop
              ? _StatusList(people: people, nudged: _nudged, onNudge: _nudge)
              : _StatusRow(
                  people: people,
                  onNudge: _nudge,
                  gap: switch (size) {
                    null => AppSpacing.gap12,
                    ScreenSize.phone => 10,
                    _ => AppSpacing.gap20,
                  },
                );
          feed = _FeedList(
            days: days,
            today: today,
            groupNames: groupNames,
            isAmened: (u) => _amened(u, user.uid),
            amenCount: (u) {
              final source = u.likerUids.contains(user.uid);
              final now = _amened(u, user.uid);
              return u.likerUids.length + (now == source ? 0 : (now ? 1 : -1));
            },
            onAmen: _toggleAmen,
          );
        }

        final chips = groups != null && groups.isNotEmpty
            ? _GroupFilterChips(
                groups: groups,
                selectedId: widget.selectedGroupId,
                onSelected: widget.onSelectGroup,
              )
            : null;
        final banner = selectedGroup == null
            ? null
            : GroupStreakBanner(
                key: ValueKey('group-streak-${selectedGroup.id}'),
                group: selectedGroup,
                today: widget.dateProvider(),
                streakService: widget.groupStreakService,
              );
        final feedSection = SkeletonLoader(
          loading: loading,
          skeleton: const _FeedSkeleton(),
          child: feed,
        );

        if (size == ScreenSize.laptop) {
          return _buildLaptop(
            context,
            chips: chips,
            feed: feedSection,
            banner: banner,
            people: SkeletonLoader(
              loading: loading,
              skeleton: const Padding(
                padding: AppSpacing.horizontal,
                child: WebCard(child: ListRowsSkeleton(count: 6)),
              ),
              child: statusRow,
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // A tablet has room for the streak beside the chips.
            if (size == ScreenSize.tablet && chips != null && banner != null)
              Row(
                children: [
                  Expanded(child: chips),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: IntrinsicWidth(child: banner),
                  ),
                ],
              )
            else ...[
              if (chips != null) chips,
              if (banner != null) ...[
                SizedBox(
                  height: size == null ? AppSpacing.gap8 : AppSpacing.gap12,
                ),
                banner,
              ],
            ],
            SizedBox(
              height: size == null ? AppSpacing.gap8 : AppSpacing.gap16,
            ),
            SkeletonLoader(
              loading: loading,
              skeleton: const _StatusRowSkeleton(),
              child: statusRow,
            ),
            Padding(
              padding: AppSpacing.horizontal,
              child: Divider(height: AppSpacing.gap24, color: colors.border),
            ),
            feedSection,
            const SizedBox(height: AppSpacing.gap32),
          ],
        );
      },
    );
  }

  /// The website's two columns: the Feed, and beside it today's people.
  Widget _buildLaptop(
    BuildContext context, {
    required Widget? chips,
    required Widget feed,
    required Widget? banner,
    required Widget people,
  }) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Each column brings hPadding on both sides, so 8 between them reads
        // as 48; the content splits 1.75 to 1.
        const inset = AppSpacing.hPadding * 2;
        final content = constraints.maxWidth - inset * 2 - AppSpacing.gap8;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (chips != null) chips,
                  const SizedBox(height: AppSpacing.gap8),
                  feed,
                  const SizedBox(height: AppSpacing.gap32),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.gap8),
            SizedBox(
              width: content / 2.75 + inset,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (banner != null) ...[
                    banner,
                    const SizedBox(height: AppSpacing.gap16),
                  ],
                  Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.centerLeft,
                    padding: AppSpacing.horizontal,
                    child: Semantics(
                      header: true,
                      child: Text(
                        context.l10n.webCircleToday,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontSize: 15,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  people,
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// The reader first, then not-yet (who a Nudge reaches), then shown up
  /// with the freshest mark first.
  List<_StatusPerson> _statusPeople({
    required FeedSource source,
    required List<CircleMember> circle,
    required Set<String> selectedGroupIds,
    required User user,
    required String todayKey,
  }) {
    final selfShownUp =
        source.entries.any((e) => e.uid == user.uid && e.dateKey == todayKey);
    final marks = <String, DateTime>{};
    for (final e in source.entries) {
      if (e.dateKey != todayKey) continue;
      if (!selectedGroupIds.contains(e.groupId)) continue;
      final t = e.timestamp ?? DateTime(0);
      if (marks[e.uid] == null || t.isAfter(marks[e.uid]!)) marks[e.uid] = t;
    }
    final others = [
      for (final m in circle)
        if (m.groupIds.any(selectedGroupIds.contains))
          _StatusPerson(
            uid: m.uid,
            name: (m.name ?? context.l10n.communityReaderFallback)
                .trim()
                .split(' ')
                .first,
            photoUrl: m.photoUrl,
            shownUp: marks.containsKey(m.uid),
          ),
    ]..sort((a, b) {
        if (a.shownUp != b.shownUp) return a.shownUp ? 1 : -1;
        return (marks[b.uid] ?? DateTime(0))
            .compareTo(marks[a.uid] ?? DateTime(0));
      });
    return [
      _StatusPerson(
        uid: user.uid,
        name: context.l10n.communityYou,
        photoUrl: user.photoURL,
        shownUp: selfShownUp,
        isMe: true,
        avatarName: user.displayName,
      ),
      ...others,
    ];
  }
}

class _StatusPerson {
  final String uid;
  final String name;
  final String? photoUrl;
  final bool shownUp;
  final bool isMe;
  final String? avatarName;

  const _StatusPerson({
    required this.uid,
    required this.name,
    required this.photoUrl,
    required this.shownUp,
    this.isMe = false,
    this.avatarName,
  });
}

/// Today's status across the Circle: a solid ring for Shown up, a dashed one
/// for not yet. Tapping a not-yet person — co-member or Friend — opens the
/// Nudge sheet; a Friend's sheet opens from the Feed.
class _StatusRow extends StatelessWidget {
  final List<_StatusPerson> people;
  final ValueChanged<_StatusPerson> onNudge;
  final double gap;

  const _StatusRow({
    required this.people,
    required this.onNudge,
    required this.gap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final colors = AppColors.of(context);
    return SizedBox(
      // 64 for the ringed avatar and gap, plus one name line that grows with
      // the system text size (84 at 1.0).
      height: 68 + MediaQuery.textScalerOf(context).scale(16),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: AppSpacing.horizontal,
        children: [
          for (final p in people)
            Padding(
              key: ValueKey('status_${p.uid}'),
              padding: EdgeInsets.only(right: gap),
              child: Semantics(
                button: !p.isMe,
                label: p.shownUp
                    ? context.l10n.communityStatusShownUp(p.name)
                    : p.isMe
                        ? context.l10n.communityStatusNotYet(p.name)
                        : context.l10n.communityStatusNotYetNudge(p.name),
                excludeSemantics: true,
                child: InkWell(
                  onTap: p.isMe || p.shownUp ? null : () => onNudge(p),
                  borderRadius: BorderRadius.circular(AppSpacing.rChip),
                  child: SizedBox(
                    width: 60,
                    child: Column(
                      children: [
                        CustomPaint(
                          painter: _RingPainter(
                            color: p.shownUp
                                ? colorScheme.primary
                                : colors.primaryLine,
                            dashed: !p.shownUp,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.gap4),
                            child: _PersonAvatar(
                              name: p.avatarName ?? p.name,
                              photoUrl: p.photoUrl,
                              size: 48,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.gap4),
                        Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: p.shownUp
                                ? colorScheme.onSurface
                                : colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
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

/// The website's laptop form of the status row: a card of people, each with
/// today's state and, for those not yet read, a Nudge.
class _StatusList extends StatelessWidget {
  final List<_StatusPerson> people;
  final Set<String> nudged;
  final ValueChanged<_StatusPerson> onNudge;

  const _StatusList({
    required this.people,
    required this.nudged,
    required this.onNudge,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final l10n = context.l10n;
    return Padding(
      padding: AppSpacing.horizontal,
      child: WebCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gap20,
          vertical: AppSpacing.gap8,
        ),
        child: Column(
          children: [
            for (final (i, p) in people.indexed) ...[
              if (i > 0) Divider(height: 1, color: colors.border),
              ConstrainedBox(
                key: ValueKey('status_${p.uid}'),
                constraints: const BoxConstraints(minHeight: 62),
                child: Row(
                  children: [
                    CustomPaint(
                      painter: _RingPainter(
                        color: p.shownUp
                            ? colorScheme.primary
                            : colors.primaryLine,
                        dashed: !p.shownUp,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.gap4),
                        child: _PersonAvatar(
                          name: p.avatarName ?? p.name,
                          photoUrl: p.photoUrl,
                          size: 34,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.gap12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            p.name,
                            style: theme.textTheme.titleSmall
                                ?.copyWith(fontSize: 15),
                          ),
                          Text(
                            p.shownUp
                                ? l10n.groupMembersReadToday
                                : nudged.contains(p.uid)
                                    ? l10n.webNudgeSent
                                    : l10n.groupMembersNotYetToday,
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    if (!p.isMe && !p.shownUp && !nudged.contains(p.uid))
                      TextButton(
                        style: WebButtons.soft(context),
                        onPressed: () => onNudge(p),
                        child: Text(
                          l10n.groupMembersNudge,
                          semanticsLabel: '${l10n.groupMembersNudge} ${p.name}',
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final Color color;
  final bool dashed;

  const _RingPainter({required this.color, required this.dashed});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 2.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 - stroke / 2,
    );
    if (!dashed) {
      canvas.drawOval(rect, paint);
      return;
    }
    const dashes = 18;
    const step = 2 * math.pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * step, step * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.color != color || old.dashed != dashed;
}

class _PersonAvatar extends StatelessWidget {
  final String? name;
  final String? photoUrl;
  final double size;

  const _PersonAvatar({
    required this.name,
    required this.photoUrl,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final initial = (name?.trim().isNotEmpty ?? false)
        ? name!.trim()[0].toUpperCase()
        : null;
    final fallback = initial == null
        ? Icon(
            Icons.person_outline_rounded,
            size: size / 2,
            color: colorScheme.onSurfaceVariant,
          )
        : Text(
            initial,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: size * 0.36,
                ),
          );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colorScheme.surfaceContainerHighest,
      ),
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      child: photoUrl != null
          ? CachedNetworkImage(
              imageUrl: photoUrl!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              placeholder: (context, url) => fallback,
              errorWidget: (context, url, error) => fallback,
            )
          : fallback,
    );
  }
}

/// The Feed: day headings over updates, newest first, closing on
/// "That's the week". Today with nothing posted reads as not-yet.
class _FeedList extends StatelessWidget {
  final List<FeedDay> days;
  final DateTime today;
  final Map<String, String> groupNames;
  final bool Function(FeedUpdate) isAmened;
  final int Function(FeedUpdate) amenCount;
  final ValueChanged<FeedUpdate> onAmen;

  const _FeedList({
    required this.days,
    required this.today,
    required this.groupNames,
    required this.isAmened,
    required this.amenCount,
    required this.onAmen,
  });

  String _heading(BuildContext context, FeedDay day) {
    final l10n = context.l10n;
    final keys = FeedService.dateKeysFor(today);
    if (day.dateKey == keys[0]) return l10n.communityFeedToday;
    if (day.dateKey == keys[1]) return l10n.communityFeedYesterday;
    return DateFormat(l10n.communityFeedDayFormat, _localeName(context))
        .format(day.date)
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final todayKey = FeedService.dateKeysFor(today).first;
    final hasToday = days.isNotEmpty && days.first.dateKey == todayKey;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!hasToday)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.hPadding,
                AppSpacing.gap24, AppSpacing.hPadding, AppSpacing.gap24),
            child: Column(
              children: [
                Text(
                  context.l10n.communityFeedEmptyTitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.gap4),
                Text(
                  context.l10n.communityFeedEmptyBody,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        for (final day in days) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.hPadding,
                AppSpacing.gap16, AppSpacing.hPadding, AppSpacing.gap8),
            child: Text(
              _heading(context, day),
              style: AppTextStyles.caption(context).copyWith(
                color: Breakpoints.web
                    ? colorScheme.onSurfaceVariant
                    : colorScheme.outline,
              ),
            ),
          ),
          for (final update in day.updates)
            _UpdateTile(
              key: ValueKey('feed_${update.key}'),
              update: update,
              isToday: day.dateKey == todayKey,
              groupNames: groupNames,
              amened: isAmened(update),
              amenCount: amenCount(update),
              onAmen: () => onAmen(update),
            ),
        ],
        if (days.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.gap24),
            child: Text(
              context.l10n.communityFeedEnd,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.outline,
              ),
            ),
          ),
      ],
    );
  }
}

class _UpdateTile extends StatelessWidget {
  final FeedUpdate update;
  final bool isToday;
  final Map<String, String> groupNames;
  final bool amened;
  final int amenCount;
  final VoidCallback onAmen;

  const _UpdateTile({
    super.key,
    required this.update,
    required this.isToday,
    required this.groupNames,
    required this.amened,
    required this.amenCount,
    required this.onAmen,
  });

  /// "9:05 AM" in English; the locale's own clock elsewhere.
  static String _time(DateTime t, String locale) =>
      DateFormat.jm(locale).format(t).replaceAll('\u202f', ' ');

  String _headline(BuildContext context) {
    final l10n = context.l10n;
    final name = update.people.first.name;
    // The reader's own lines have their own keys so the verb agrees with
    // "you" (Spanish "Leíste", not "Tú leyó").
    final isMe = update.people.first.isMe;
    switch (update.kind) {
      case FeedUpdateKind.milestone:
        return switch (update.milestone!.scope) {
          ReadThroughScope.oldTestament => isMe
              ? l10n.communityFeedFinishedOldTestamentMe
              : l10n.communityFeedFinishedOldTestament(name),
          ReadThroughScope.newTestament => isMe
              ? l10n.communityFeedFinishedNewTestamentMe
              : l10n.communityFeedFinishedNewTestament(name),
          ReadThroughScope.wholeBible => isMe
              ? l10n.communityFeedFinishedWholeBibleMe
              : l10n.communityFeedFinishedWholeBible(name),
        };
      case FeedUpdateKind.day:
        final reading = update.reading;
        if (reading != null) {
          final ref = context.bibleRef(reading);
          return isMe
              ? l10n.communityFeedReadMe(ref)
              : l10n.communityFeedRead(name, ref);
        }
        return isMe
            ? l10n.communityFeedShowedUpMe
            : l10n.communityFeedShowedUp(name);
      case FeedUpdateKind.grouped:
        final names = [
          for (final p in update.people)
            p.isMe ? l10n.communityFeedYouLower : p.name,
        ];
        final who = names.length > 3
            ? l10n.communityFeedNamesMany(names[0], names[1], names.length - 2)
            : names.length == 2
                ? l10n.communityFeedNamesTwo(names[0], names[1])
                : l10n.communityFeedNamesThree(names[0], names[1], names[2]);
        return isToday
            ? l10n.communityFeedGroupedReadToday(who)
            : l10n.communityFeedGroupedRead(who);
    }
  }

  String _meta(BuildContext context) {
    final groups = [
      for (final id in update.groupIds)
        if (groupNames[id] != null) groupNames[id]!,
    ]..sort();
    return [
      if (update.time != null) _time(update.time!, _localeName(context)),
      if (groups.isNotEmpty) groups.join(', '),
    ].join(' · ');
  }

  /// The website's row: the Amen button at the end, and a milestone's
  /// headline in the serif face.
  Widget _buildWeb(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isMilestone = update.kind == FeedUpdateKind.milestone;
    final phone = Breakpoints.of(context) == ScreenSize.phone;
    // With very large text the button goes under the words.
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final meta = _meta(context);
    final amen = _AmenPill(
      key: ValueKey('amen_${update.key}'),
      amened: amened,
      count: amenCount,
      onTap: onAmen,
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isMilestone)
          Text(
            context.l10n.communityMilestoneLabel,
            style: AppTextStyles.caption(context).copyWith(
              color: colorScheme.onTertiaryContainer,
            ),
          ),
        Text(
          _headline(context),
          style: isMilestone
              ? theme.textTheme.titleLarge?.copyWith(
                  fontSize: phone ? 18 : 21,
                  height: 1.35,
                )
              : theme.textTheme.titleMedium,
        ),
        if (meta.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.gap2),
          Text(meta, style: theme.textTheme.bodyMedium),
        ],
        if (stacked) ...[const SizedBox(height: AppSpacing.gap8), amen],
      ],
    );

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.hPadding,
        vertical: isMilestone ? AppSpacing.gap4 : 0,
      ),
      child: Container(
        padding: isMilestone
            ? const EdgeInsets.all(AppSpacing.gap16)
            : const EdgeInsets.symmetric(vertical: AppSpacing.gap12),
        decoration: isMilestone
            ? BoxDecoration(
                color: colorScheme.tertiaryContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(AppSpacing.rCard),
              )
            : null,
        child: Row(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // One face, so that every row's words line up.
                  _PersonAvatar(
                    name: update.people.first.avatarName,
                    photoUrl: update.people.first.photoUrl,
                    size: 44,
                  ),
                  const SizedBox(width: AppSpacing.gap12),
                  Expanded(child: words),
                ],
              ),
            ),
            if (!stacked) ...[const SizedBox(width: AppSpacing.gap12), amen],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.web) return _buildWeb(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isMilestone = update.kind == FeedUpdateKind.milestone;
    final meta = _meta(context);

    final Widget leading = switch (update.kind) {
      FeedUpdateKind.grouped => _StackedAvatars(people: update.people),
      _ => _PersonAvatar(
          name: update.people.first.avatarName,
          photoUrl: update.people.first.photoUrl,
          size: 40,
        ),
    };

    final body = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        leading,
        const SizedBox(width: AppSpacing.gap12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isMilestone) ...[
                Text(
                  context.l10n.communityMilestoneLabel,
                  style: AppTextStyles.caption(context).copyWith(
                    color: colorScheme.onTertiaryContainer,
                  ),
                ),
                const SizedBox(height: AppSpacing.gap2),
              ],
              Text(
                _headline(context),
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: isMilestone
                      ? colorScheme.onTertiaryContainer
                      : colorScheme.onSurface,
                ),
              ),
              if (meta.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.gap2),
                Text(
                  meta,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isMilestone
                        ? colorScheme.onTertiaryContainer
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.gap8),
              _AmenPill(
                key: ValueKey('amen_${update.key}'),
                amened: amened,
                count: amenCount,
                onTap: onAmen,
              ),
            ],
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.hPadding,
        vertical: AppSpacing.gap8,
      ),
      child: isMilestone
          ? Container(
              padding: const EdgeInsets.all(AppSpacing.gap12),
              decoration: BoxDecoration(
                color: colorScheme.tertiaryContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(AppSpacing.rCard),
              ),
              child: body,
            )
          : body,
    );
  }
}

class _StackedAvatars extends StatelessWidget {
  final List<FeedPerson> people;

  const _StackedAvatars({required this.people});

  @override
  Widget build(BuildContext context) {
    const size = 28.0;
    const step = 14.0;
    final shown = people.take(3).toList();
    final surface = Theme.of(context).colorScheme.surface;
    return SizedBox(
      width: size + step * (shown.length - 1),
      height: 40,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: i * step,
              top: AppSpacing.gap6,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: surface, width: 1.5),
                ),
                child: _PersonAvatar(
                  name: shown[i].avatarName,
                  photoUrl: shown[i].photoUrl,
                  size: size - 3,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AmenPill extends StatelessWidget {
  final bool amened;
  final int count;
  final VoidCallback onTap;

  const _AmenPill({
    super.key,
    required this.amened,
    required this.count,
    required this.onTap,
  });

  Widget _buildWeb(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Material(
      color: amened ? colorScheme.primary : colorScheme.surfaceContainerLowest,
      shape: StadiumBorder(
        side: BorderSide(color: AppColors.of(context).primaryLine),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap16),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                count > 0
                    ? context.l10n.communityAmenWithCount(count)
                    : context.l10n.communityAmen,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: amened ? colorScheme.onPrimary : colorScheme.primary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final color = amened ? colorScheme.primary : colorScheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: amened,
      label: count > 0
          ? context.l10n.communityAmenWithCount(count)
          : context.l10n.communityAmen,
      excludeSemantics: true,
      child: Breakpoints.web
          ? _buildWeb(context)
          : Material(
              color: amened ? colors.primarySoft : Colors.transparent,
              shape: StadiumBorder(
                side: BorderSide(
                    color: amened ? colors.primaryLine : colors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 36),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.gap12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          amened
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: AppSpacing.iconSm,
                          color: color,
                        ),
                        const SizedBox(width: AppSpacing.gap6),
                        Text(
                          context.l10n.communityAmen,
                          style: theme.textTheme.labelMedium
                              ?.copyWith(color: color),
                        ),
                        if (count > 0) ...[
                          const SizedBox(width: AppSpacing.gap6),
                          Text(
                            '$count',
                            style: theme.textTheme.labelMedium
                                ?.copyWith(color: color),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _StatusRowSkeleton extends StatelessWidget {
  const _StatusRowSkeleton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      // 64 for the ringed avatar and gap, plus one name line that grows with
      // the system text size (84 at 1.0).
      height: 68 + MediaQuery.textScalerOf(context).scale(16),
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        padding: AppSpacing.horizontal,
        children: [
          for (var i = 0; i < 5; i++)
            const Padding(
              padding: EdgeInsets.only(right: AppSpacing.gap12),
              child: SizedBox(
                width: 60,
                child: Column(
                  children: [
                    Skeleton(width: 56, height: 56, shape: CircleBorder()),
                    SizedBox(height: AppSpacing.gap6),
                    Skeleton(width: 36, height: 10),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FeedSkeleton extends StatelessWidget {
  const _FeedSkeleton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AppSpacing.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.gap16),
          const Skeleton(width: 56, height: 10),
          for (var i = 0; i < 4; i++)
            const Padding(
              padding: EdgeInsets.only(top: AppSpacing.gap16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Skeleton(width: 40, height: 40, shape: CircleBorder()),
                  SizedBox(width: AppSpacing.gap12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Skeleton(width: 180, height: 14),
                        SizedBox(height: AppSpacing.gap6),
                        Skeleton(width: 110, height: 10),
                        SizedBox(height: AppSpacing.gap8),
                        Skeleton(width: 72, height: 28),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The Invite sheet: every way to bring people in, then the reader's Groups,
/// each opening its Group page. [onSelected] closes the sheet and runs the
/// chosen action on the page's context.
class _InviteSheet extends StatelessWidget {
  final List<Group> groups;
  final void Function(void Function(BuildContext pageContext)) onSelected;
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final GroupService groupService;
  final NudgeService nudgeService;
  final VibrationService vibrationService;
  final DateTime Function() dateProvider;

  const _InviteSheet({
    required this.groups,
    required this.onSelected,
    required this.auth,
    required this.firestore,
    required this.groupService,
    required this.nudgeService,
    required this.vibrationService,
    required this.dateProvider,
  });

  void _shareCode(BuildContext context) {
    void open(Group group) {
      vibrationService.lightImpact();
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ShareCodePage(
          group: group,
          groupService: groupService,
          vibrationService: vibrationService,
        ),
      ));
    }

    if (groups.length == 1) return open(groups.first);
    showAppSheet<void>(
      context: context,
      builder: (sheetContext) => _SheetBody(
        title: context.l10n.communityShareWhichCode,
        children: [
          for (final group in groups)
            _SheetRow(
              icon: Icons.groups_outlined,
              label: group.name,
              onTap: () {
                Navigator.of(sheetContext).pop();
                open(group);
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return _SheetBody(
      title: context.l10n.communityBringPeopleIn,
      children: [
        if (groups.isNotEmpty)
          _SheetRow(
            icon: Icons.ios_share_rounded,
            label: context.l10n.communityShareCode,
            onTap: () => onSelected(_shareCode),
          ),
        _SheetRow(
          icon: Icons.vpn_key_outlined,
          label: context.l10n.communityHaveCode,
          onTap: () => onSelected((c) => EmptyGroupState.openHaveCode(
                c,
                groupService: groupService,
                auth: auth,
                vibrationService: vibrationService,
              )),
        ),
        _SheetRow(
          icon: Icons.search_rounded,
          label: context.l10n.communityFindGroup,
          onTap: () => onSelected((c) => EmptyGroupState.openFindGroup(
                c,
                groupService: groupService,
                auth: auth,
                vibrationService: vibrationService,
              )),
        ),
        _SheetRow(
          icon: Icons.add_rounded,
          label: context.l10n.communityCreateGroup,
          onTap: () => onSelected((c) => EmptyGroupState.openCreateGroup(
                c,
                firestore: firestore,
                auth: auth,
                groupService: groupService,
                vibrationService: vibrationService,
              )),
        ),
        if (groups.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
                0, AppSpacing.gap16, 0, AppSpacing.gap4),
            child: Text(
              context.l10n.communityYourGroups,
              style: AppTextStyles.caption(context).copyWith(
                color: colorScheme.outline,
              ),
            ),
          ),
          for (final group in groups)
            _SheetRow(
              icon: Icons.groups_outlined,
              label: group.name,
              detail:
                  '${context.l10n.communityMemberCount(group.memberCount)} · '
                  '${_readingLabel(context, group)}',
              trailing: true,
              onTap: () => onSelected((c) {
                vibrationService.lightImpact();
                Navigator.of(c).push(MaterialPageRoute(
                  builder: (_) => GroupMembersPage(
                    group: group,
                    groupService: groupService,
                    nudgeService: nudgeService,
                    auth: auth,
                    vibrationService: vibrationService,
                    currentDate: dateProvider(),
                  ),
                ));
              }),
            ),
        ],
      ],
    );
  }
}

/// Beside the website's Invite code: the other ways into a group, then the
/// reader's Groups, each opening its Group page.
class _InviteAside extends StatelessWidget {
  final List<Group> groups;
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final GroupService groupService;
  final NudgeService nudgeService;
  final VibrationService vibrationService;
  final DateTime Function() dateProvider;

  const _InviteAside({
    required this.groups,
    required this.auth,
    required this.firestore,
    required this.groupService,
    required this.nudgeService,
    required this.vibrationService,
    required this.dateProvider,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WebAside(
          title: l10n.webLookingForGroup,
          rows: [
            WebLinkRow(
              title: l10n.joinByCodeTitle,
              detail: l10n.webEnterCodeDetail,
              minHeight: 72,
              onTap: () => EmptyGroupState.openHaveCode(
                context,
                groupService: groupService,
                auth: auth,
                vibrationService: vibrationService,
                replace: true,
              ),
            ),
            WebLinkRow(
              title: l10n.communityFindGroup,
              detail: l10n.webFindGroupDetail,
              minHeight: 72,
              onTap: () => EmptyGroupState.openFindGroup(
                context,
                groupService: groupService,
                auth: auth,
                vibrationService: vibrationService,
                replace: true,
              ),
            ),
            WebLinkRow(
              title: l10n.communityCreateGroup,
              detail: l10n.webCreateGroupDetail,
              minHeight: 72,
              onTap: () => EmptyGroupState.openCreateGroup(
                context,
                firestore: firestore,
                auth: auth,
                groupService: groupService,
                vibrationService: vibrationService,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gap24),
        Semantics(
          header: true,
          child: Text(
            l10n.communityYourGroups,
            style: AppTextStyles.caption(context).copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.gap8),
        WebRows(
          children: [
            for (final group in groups)
              WebLinkRow(
                title: group.name,
                detail: '${l10n.communityMemberCount(group.memberCount)} · '
                    '${_readingLabel(context, group)}',
                onTap: () {
                  vibrationService.lightImpact();
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => GroupMembersPage(
                      group: group,
                      groupService: groupService,
                      nudgeService: nudgeService,
                      auth: auth,
                      vibrationService: vibrationService,
                      currentDate: dateProvider(),
                    ),
                  ));
                },
              ),
          ],
        ),
      ],
    );
  }
}

class _SheetBody extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SheetBody({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.hPadding, AppSpacing.gap12,
          AppSpacing.hPadding, AppSpacing.gap24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.gap8),
          ...children,
        ],
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? detail;
  final bool trailing;
  final VoidCallback onTap;

  const _SheetRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.detail,
    this.trailing = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.rChip),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Icon(icon, size: AppSpacing.iconMd, color: colorScheme.primary),
            const SizedBox(width: AppSpacing.gap12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: theme.textTheme.bodyLarge),
                  if (detail != null)
                    Text(
                      detail!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing)
              Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
  }
}

/// The locale for intl date formats; English when none is in the tree.
String _localeName(BuildContext context) =>
    Localizations.maybeLocaleOf(context)?.toString() ?? 'en';
