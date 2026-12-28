import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import '../widgets/community/web_page.dart';
import '../widgets/skeletons/list_rows_skeleton.dart';

import '../models/group.dart';
import '../models/group_invite.dart';
import '../models/group_member_progress.dart';
import '../models/group_member_role.dart';
import '../services/error_logger.dart';
import '../services/nudge_service.dart';
import '../services/group_service.dart';
import '../services/vibration_service.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/common_styles.dart';
import '../widgets/skeleton_loader.dart';
import '../widgets/skeleton.dart';
import '../widgets/sub_header.dart';
import '../widgets/nudge_sheet.dart';
import 'edit_group_page.dart';
import 'share_code_page.dart';

/// Roster management for a reading group: roles, per-member read status,
/// nudge, promote / transfer ownership / remove, and pending invites.
class GroupMembersPage extends StatefulWidget {
  /// The group whose members are being managed.
  final Group group;

  /// Service for group operations.
  final GroupService groupService;

  /// Service used to send nudges.
  final NudgeService nudgeService;

  /// Authentication used to identify the current user.
  final FirebaseAuth auth;

  /// Haptics service.
  final VibrationService vibrationService;

  /// Date used to compute today's read status.
  final DateTime? currentDate;

  /// Creates a [GroupMembersPage].
  const GroupMembersPage({
    super.key,
    required this.group,
    required this.groupService,
    required this.nudgeService,
    required this.auth,
    required this.vibrationService,
    this.currentDate,
  });

  @override
  State<GroupMembersPage> createState() => _GroupMembersPageState();
}

class _GroupMembersPageState extends State<GroupMembersPage> {
  late final DateTime _date;
  final Map<String, bool> _callerCheckInOverrides = {};

  @override
  void initState() {
    super.initState();
    _date = widget.currentDate ?? DateTime.now();
  }

  String? get _myUid => widget.auth.currentUser?.uid;

  Future<void> _toggleCallerCheckIn(
    String uid,
    bool enabled,
    bool previous,
  ) async {
    unawaited(widget.vibrationService.lightImpact());
    setState(() => _callerCheckInOverrides[uid] = enabled);
    try {
      await widget.groupService.setCallerCheckIn(
        groupId: widget.group.id,
        uid: uid,
        enabled: enabled,
      );
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (!mounted) return;
      setState(() => _callerCheckInOverrides[uid] = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.groupMembersCallerCheckInFailed)),
      );
    }
  }

  Widget _buildCallerCheckInCard(List<GroupMemberRole> roster) {
    final uid = _myUid;
    if (uid == null) return const SizedBox.shrink();
    final me = roster.where((m) => m.uid == uid).firstOrNull;
    if (me == null) return const SizedBox.shrink();
    final enabled = _callerCheckInOverrides[uid] ?? me.callerCheckIn;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final web = Breakpoints.web;
    return Material(
      color: web
          ? colorScheme.surfaceContainerLowest
          : colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          web ? AppSpacing.rCard : AppSpacing.rInset,
        ),
        side: web
            ? BorderSide(color: AppColors.of(context).border)
            : BorderSide(color: colorScheme.outlineVariant, width: 0.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        key: const Key('group-members-caller-checkin'),
        contentPadding: EdgeInsets.symmetric(
          horizontal: web ? AppSpacing.gap20 : AppSpacing.gap12,
          vertical: web ? AppSpacing.gap8 : AppSpacing.gap4,
        ),
        title: Text(
          context.l10n.groupMembersCallerCheckInTitle,
          style: theme.textTheme.titleMedium,
        ),
        subtitle: Text(
          context.l10n.groupMembersCallerCheckInSubtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        value: enabled,
        onChanged: (value) => _toggleCallerCheckIn(uid, value, enabled),
      ),
    );
  }

  /// The website's layout: the roster, with inviting, settings and pending
  /// invites beside it.
  Widget _buildWeb(BuildContext context) {
    return StreamBuilder<List<GroupMemberRole>>(
      stream: widget.groupService.membersWithRoles(widget.group.id),
      builder: (context, rolesSnap) {
        final roster = rolesSnap.data;
        return StreamBuilder<List<GroupMemberProgressData>>(
          stream: widget.groupService.memberDailyCompletion(
            widget.group.id,
            date: _date,
          ),
          builder: (context, readSnap) {
            final l10n = context.l10n;
            final readByUid = <String, double>{
              for (final m in readSnap.data ?? <GroupMemberProgressData>[])
                m.uid: m.completion,
            };
            return WebSubPage(
              backLabel: widget.group.name,
              title: l10n.groupMembersTitle,
              titleGap: 14,
              side: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WebRows(
                    children: [
                      WebLinkRow(
                        key: const Key('group_members_invite_row'),
                        title: l10n.groupMembersInvitePeople,
                        detail: l10n.groupMembersShareLinkOrCode,
                        minHeight: 70,
                        onTap: _openInvite,
                      ),
                      WebLinkRow(
                        title: l10n.groupMembersGroupSettings,
                        detail: l10n.groupMembersGroupSettingsDetail,
                        minHeight: 70,
                        onTap: _openGroupSettings,
                      ),
                    ],
                  ),
                  if (roster != null) _buildWebPendingInvites(roster),
                ],
              ),
              child: rolesSnap.hasError
                  ? Text(l10n.groupMembersLoadFailed)
                  : SkeletonLoader(
                      loading: roster == null,
                      skeleton:
                          const WebCard(child: ListRowsSkeleton(count: 6)),
                      child: roster == null
                          ? const SizedBox.shrink()
                          : _buildWebRoster(roster, readByUid),
                    ),
            );
          },
        );
      },
    );
  }

  Widget _buildWebRoster(
    List<GroupMemberRole> roster,
    Map<String, double> readByUid,
  ) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final myRole = _myRole(roster);
    bool isRead(GroupMemberRole m) => (readByUid[m.uid] ?? 0) >= 1.0;
    final readCount = roster.where(isRead).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${l10n.communityMemberCount(roster.length)} · '
          '${l10n.groupMembersReadTodayCount(readCount)}',
          style: theme.textTheme.bodyLarge?.copyWith(
            fontSize: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.gap16),
        WebRows(
          children: [
            for (final member in _sorted(roster))
              _buildWebMemberRow(member, isRead(member), myRole),
          ],
        ),
        const SizedBox(height: AppSpacing.gap12),
        _buildCallerCheckInCard(roster),
      ],
    );
  }

  Widget _buildWebMemberRow(
    GroupMemberRole member,
    bool isRead,
    String myRole,
  ) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final isMe = member.uid == _myUid;
    final name = isMe
        ? l10n.groupMembersYou
        : (member.name ?? l10n.groupMembersMemberFallback);
    final stackRole = Breakpoints.of(context) == ScreenSize.phone &&
        ((!isMe && !isRead) ||
            MediaQuery.sizeOf(context).width < 360 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 72),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gap20,
          vertical: 10,
        ),
        child: Row(
          children: [
            CustomPaint(
              foregroundPainter: _WebRingPainter(
                color: isRead ? colorScheme.primary : colors.primaryLine,
                dashed: !isRead,
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.gap4),
                child: _MemberAvatar(
                  name: member.name,
                  photoUrl: member.photoUrl,
                  size: 36,
                  read: false,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.gap12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name, style: theme.textTheme.titleMedium),
                  Text(
                    isRead
                        ? l10n.groupMembersReadToday
                        : l10n.groupMembersNotYetToday,
                    style: theme.textTheme.bodyMedium,
                  ),
                  // Under the name where the row has no room for it.
                  if (member.role != 'member' && stackRole) ...[
                    const SizedBox(height: AppSpacing.gap4),
                    RoleBadge(role: member.role),
                  ],
                ],
              ),
            ),
            if (!stackRole) ...[
              const SizedBox(width: AppSpacing.gap8),
              RoleBadge(role: member.role),
            ],
            if (!isMe && !isRead) ...[
              const SizedBox(width: AppSpacing.gap8),
              TextButton(
                style: WebButtons.soft(context),
                onPressed: () => _nudge(member),
                child: Text(
                  l10n.groupMembersNudge,
                  semanticsLabel: '${l10n.groupMembersNudge} $name',
                ),
              ),
            ],
            if (_canManage(member, myRole)) ...[
              const SizedBox(width: AppSpacing.gap8),
              IconButton(
                icon: const Icon(Icons.more_horiz),
                tooltip: l10n.groupMembersManageTooltip(
                  member.name ?? l10n.groupMembersMemberLower,
                ),
                onPressed: () => _openActionSheet(member, myRole),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWebPendingInvites(List<GroupMemberRole> roster) {
    final myRole = _myRole(roster);
    final canManage = myRole == 'owner' || myRole == 'admin';
    return StreamBuilder<List<GroupInvite>>(
      stream: widget.groupService.pendingInvites(widget.group.id),
      builder: (context, snap) {
        final invites = snap.data ?? <GroupInvite>[];
        if (invites.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.gap24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WebSectionLabel(
                context.l10n.groupMembersPendingCount(invites.length),
              ),
              WebRows(
                children: [
                  for (final invite in invites)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.gap20,
                        vertical: AppSpacing.gap12,
                      ),
                      child: Row(
                        children: [
                          _MemberAvatar(
                            name: invite.recipientUid,
                            photoUrl: null,
                            size: 38,
                            read: false,
                          ),
                          const SizedBox(width: AppSpacing.gap12),
                          Expanded(
                            child: Text(
                              invite.recipientUid,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          if (canManage)
                            OutlinedButton(
                              style: WebButtons.outlined(context, height: 44),
                              onPressed: () => _cancelInvite(invite),
                              child: Text(context.l10n.groupMembersCancel),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.web) return _buildWeb(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            SubHeader(
              title: context.l10n.groupMembersTitle,
              onBack: () => Navigator.of(context).maybePop(),
              right: IconButton(
                key: const Key('group_members_invite_action'),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                tooltip: context.l10n.groupMembersInvitePeople,
                onPressed: _openInvite,
              ),
            ),
            Expanded(
              child: Container(
                decoration: CommonStyles.backgroundDecoration(
                  Theme.of(context).colorScheme,
                ),
                child: StreamBuilder<List<GroupMemberRole>>(
                  stream: widget.groupService.membersWithRoles(widget.group.id),
                  builder: (context, rolesSnap) {
                    if (rolesSnap.hasError) {
                      return Center(
                          child: Text(context.l10n.groupMembersLoadFailed));
                    }
                    final roster = rolesSnap.data;
                    return SkeletonLoader(
                      loading: roster == null,
                      skeleton: _buildSkeleton(),
                      child: roster == null
                          ? const SizedBox.shrink()
                          : _buildLoaded(roster),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoaded(List<GroupMemberRole> roster) {
    return StreamBuilder<List<GroupMemberProgressData>>(
      stream: widget.groupService.memberDailyCompletion(
        widget.group.id,
        date: _date,
      ),
      builder: (context, readSnap) {
        final readByUid = <String, double>{
          for (final m in readSnap.data ?? <GroupMemberProgressData>[])
            m.uid: m.completion,
        };
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.gap16),
          children: [
            _buildRoster(roster, readByUid),
            const SizedBox(height: AppSpacing.gap12),
            _buildCallerCheckInCard(roster),
            const SizedBox(height: AppSpacing.gap12),
            _buildInviteRow(),
            const SizedBox(height: AppSpacing.gap20),
            _buildPendingInvites(roster),
            _buildGroupSettingsLink(),
          ],
        );
      },
    );
  }

  /// Placeholder shaped like the loaded roster: header, a card of member
  /// rows, then the static invite and settings rows, which need no data.
  Widget _buildSkeleton() {
    final divider = AppColors.of(context).border;
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.gap16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  context.l10n.groupMembersTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(width: AppSpacing.gap8),
                const Skeleton(width: 22, height: 14),
              ],
            ),
            const Skeleton(width: 100, height: 14),
          ],
        ),
        const SizedBox(height: AppSpacing.gap12),
        _card(
          child: Column(
            children: [
              for (final (i, nameWidth)
                  in const [96.0, 128.0, 80.0].indexed) ...[
                if (i > 0) Divider(height: 1, color: divider),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: AppSpacing.gap12),
                  child: Row(
                    children: [
                      const Skeleton(
                        width: 38,
                        height: 38,
                        shape: CircleBorder(),
                      ),
                      const SizedBox(width: AppSpacing.gap12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Skeleton(width: nameWidth, height: 14),
                              const SizedBox(width: AppSpacing.gap8),
                              const Skeleton(width: 56, height: 18),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.gap8),
                          const Skeleton(width: 84, height: 10),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.gap12),
        _buildInviteRow(),
        const SizedBox(height: AppSpacing.gap20),
        _buildGroupSettingsLink(),
      ],
    );
  }

  Widget _card({required Widget child}) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.rInset),
        border: Border.all(color: colorScheme.outlineVariant, width: 0.5),
      ),
      child: child,
    );
  }

  String _myRole(List<GroupMemberRole> roster) {
    if (_myUid == widget.group.ownerUid) return 'owner';
    final me = roster.where((m) => m.uid == _myUid).firstOrNull;
    return me?.role ?? 'member';
  }

  /// Roles are already sorted by the service; "me" goes first within a rank.
  List<GroupMemberRole> _sorted(List<GroupMemberRole> roster) =>
      [...roster]..sort((a, b) {
          final byRole = a.roleRank.compareTo(b.roleRank);
          if (byRole != 0) return byRole;
          if (a.uid == _myUid) return -1;
          if (b.uid == _myUid) return 1;
          return 0;
        });

  /// Admins can only manage plain members; the owner anyone but themselves.
  bool _canManage(GroupMemberRole member, String myRole) =>
      (myRole == 'owner' || myRole == 'admin') &&
      member.uid != _myUid &&
      !(myRole == 'admin' && member.role != 'member');

  Widget _buildRoster(
    List<GroupMemberRole> roster,
    Map<String, double> readByUid,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final myRole = _myRole(roster);
    final readCount =
        roster.where((m) => (readByUid[m.uid] ?? 0) >= 1.0).length;

    final sorted = _sorted(roster);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              context.l10n.groupMembersHeaderCount(roster.length),
              style: theme.textTheme.titleMedium,
            ),
            Row(
              children: [
                Icon(
                  Icons.menu_book_outlined,
                  size: AppSpacing.iconSm,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.gap4),
                Text(
                  context.l10n.groupMembersReadTodayCount(readCount),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gap12),
        _card(
          child: Column(
            children: [
              for (var i = 0; i < sorted.length; i++) ...[
                if (i > 0)
                  Divider(height: 1, color: AppColors.of(context).border),
                _buildMemberRow(
                  sorted[i],
                  (readByUid[sorted[i].uid] ?? 0) >= 1.0,
                  myRole,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMemberRow(GroupMemberRole member, bool isRead, String myRole) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isMe = member.uid == _myUid;
    final manageable = _canManage(member, myRole);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.gap12),
      child: Row(
        children: [
          _MemberAvatar(
            name: member.name,
            photoUrl: member.photoUrl,
            size: 38,
            read: isRead,
          ),
          const SizedBox(width: AppSpacing.gap12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        isMe
                            ? context.l10n.groupMembersYou
                            : (member.name ??
                                context.l10n.groupMembersMemberFallback),
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.gap8),
                    RoleBadge(role: member.role),
                  ],
                ),
                const SizedBox(height: AppSpacing.gap2),
                Text(
                  isRead
                      ? context.l10n.groupMembersReadToday
                      : context.l10n.groupMembersNotYetToday,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isRead
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (!isMe && !isRead) _NudgeChip(onTap: () => _nudge(member)),
          if (manageable)
            IconButton(
              icon: const Icon(Icons.more_vert),
              tooltip: context.l10n.groupMembersManageTooltip(
                  member.name ?? context.l10n.groupMembersMemberLower),
              onPressed: () => _openActionSheet(member, myRole),
            ),
        ],
      ),
    );
  }

  Widget _buildPendingInvites(List<GroupMemberRole> roster) {
    final myRole = _myRole(roster);
    final canManage = myRole == 'owner' || myRole == 'admin';
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return StreamBuilder<List<GroupInvite>>(
      stream: widget.groupService.pendingInvites(widget.group.id),
      builder: (context, snap) {
        final invites = snap.data ?? <GroupInvite>[];
        if (invites.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.groupMembersPendingCount(invites.length),
              style: theme.textTheme.titleSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.gap8),
            _card(
              child: Column(
                children: [
                  for (var i = 0; i < invites.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, color: AppColors.of(context).border),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.gap12),
                      child: Row(
                        children: [
                          _MemberAvatar(
                            name: null,
                            photoUrl: null,
                            size: 36,
                            read: false,
                          ),
                          const SizedBox(width: AppSpacing.gap12),
                          Expanded(
                            child: Text(
                              invites[i].recipientUid,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                          if (canManage)
                            TextButton(
                              onPressed: () => _cancelInvite(invites[i]),
                              child: Text(context.l10n.groupMembersCancel),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _nudge(GroupMemberRole member) async {
    final me = widget.auth.currentUser;
    if (me == null) return;
    unawaited(widget.vibrationService.lightImpact());
    await showNudgeSheet(
      context,
      person: NudgePerson(
        name: member.name ?? context.l10n.groupMembersReaderFallback,
        photoUrl: member.photoUrl,
      ),
      vibrationService: widget.vibrationService,
      onSend: (message) async {
        try {
          return await widget.nudgeService.nudgeMember(
            currentUid: me.uid,
            memberUid: member.uid,
            currentName: me.displayName ?? 'You',
          );
        } catch (e, st) {
          ErrorLogger.log(e, st);
          rethrow;
        }
      },
    );
  }

  Future<void> _cancelInvite(GroupInvite invite) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    try {
      await widget.groupService.cancelInvite(
        groupId: widget.group.id,
        inviteeUid: invite.recipientUid,
      );
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.groupMembersCancelInviteError)),
      );
    }
  }

  void _openActionSheet(GroupMemberRole member, String myRole) {
    showAppSheet<void>(
      context: context,
      builder: (sheetContext) {
        final colorScheme = Theme.of(sheetContext).colorScheme;
        final theme = Theme.of(sheetContext);
        return Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gap20, AppSpacing.gap16,
              AppSpacing.gap20, AppSpacing.gap24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _MemberAvatar(
                    name: member.name,
                    photoUrl: member.photoUrl,
                    size: 46,
                    read: false,
                  ),
                  const SizedBox(width: AppSpacing.gap12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          member.name ??
                              context.l10n.groupMembersMemberFallback,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          _roleLabel(context, member.role),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.gap16),
              _ActionRow(
                icon: Icons.waving_hand_outlined,
                label: context.l10n.groupMembersSendNudge,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _nudge(member);
                },
              ),
              if (myRole == 'owner' && member.role == 'member')
                _ActionRow(
                  icon: Icons.shield_outlined,
                  label: context.l10n.groupMembersMakeAdmin,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _promote(member);
                  },
                ),
              if (myRole == 'owner' && member.role == 'admin')
                _ActionRow(
                  icon: Icons.remove_moderator_outlined,
                  label: context.l10n.groupMembersRemoveAdmin,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _demote(member);
                  },
                ),
              if (myRole == 'owner')
                _ActionRow(
                  icon: Icons.workspace_premium_outlined,
                  label: context.l10n.groupMembersTransferOwnership,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _confirmTransfer(member);
                  },
                ),
              _ActionRow(
                icon: Icons.person_remove_outlined,
                label: context.l10n.groupMembersRemoveFromGroup,
                danger: true,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _confirmRemove(member);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _promote(GroupMemberRole member) async {
    await _run(
      () => widget.groupService.promoteToAdmin(
        groupId: widget.group.id,
        ownerUid: widget.group.ownerUid,
        uid: member.uid,
      ),
    );
  }

  Future<void> _demote(GroupMemberRole member) async {
    await _run(
      () => widget.groupService.demoteAdmin(
        groupId: widget.group.id,
        ownerUid: widget.group.ownerUid,
        uid: member.uid,
      ),
    );
  }

  Future<void> _confirmTransfer(GroupMemberRole member) async {
    final me = _myUid;
    if (me == null) return;
    final l10n = context.l10n;
    final ok = await _confirm(
      title: l10n.groupMembersTransferTitle,
      body: l10n
          .groupMembersTransferBody(member.name ?? l10n.groupMembersThisMember),
      confirmLabel: l10n.groupMembersTransferConfirm,
    );
    if (ok != true) return;
    await _run(
      () => widget.groupService.transferOwnership(
        groupId: widget.group.id,
        currentOwnerUid: me,
        newOwnerUid: member.uid,
      ),
    );
  }

  Future<void> _confirmRemove(GroupMemberRole member) async {
    final l10n = context.l10n;
    // Anyone can join a public group from the list, so a new code would not
    // keep the removed member out.
    final offerNewCode = !await _isPublicNow();
    if (!mounted) return;
    var changeCode = offerNewCode;
    final ok = await _confirm(
      title: l10n.groupMembersRemoveTitle,
      body: l10n
          .groupMembersRemoveBody(member.name ?? l10n.groupMembersThisMember),
      confirmLabel: l10n.groupMembersRemoveConfirm,
      danger: true,
      option: !offerNewCode
          ? null
          : StatefulBuilder(
              builder: (_, setDialogState) => CheckboxListTile(
                key: const Key('group_members_change_code'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: changeCode,
                onChanged: (value) =>
                    setDialogState(() => changeCode = value ?? false),
                title: Text(l10n.groupMembersRemoveChangeCode),
                subtitle: Text(l10n.groupMembersRemoveChangeCodeDetail),
              ),
            ),
    );
    if (ok != true) return;
    await _run(() async {
      await widget.groupService.kickMember(
        groupId: widget.group.id,
        uid: member.uid,
      );
      // Only once they are out: a member could still read the new code.
      if (changeCode) await _changeCode();
    });
  }

  /// Whether the group is public now; its settings, opened from this page, may
  /// have changed that since [GroupMembersPage.group] was loaded.
  Future<bool> _isPublicNow() async {
    try {
      final snap = await widget.groupService.firestore
          .collection(GroupCollections.groups)
          .doc(widget.group.id)
          .get();
      return snap.data()?['isPublic'] as bool? ?? widget.group.isPublic;
    } catch (e, st) {
      ErrorLogger.log(e, st);
      return widget.group.isPublic;
    }
  }

  /// Replaces the join code after a removal. The member is already out, so a
  /// failure is reported as the code's alone.
  Future<void> _changeCode() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    String message;
    try {
      await widget.groupService.joinCodeService.regenerate(widget.group.id);
      message = l10n.shareCodeRegenerated;
    } catch (e, st) {
      ErrorLogger.log(e, st);
      message = l10n.groupMembersRemoveCodeFailed;
    }
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool?> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
    bool danger = false,
    Widget? option,
  }) {
    return showDialog<bool>(
      context: context,
      barrierColor: AppColors.of(context).scrim,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: option == null
            ? Text(body)
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(body),
                    const SizedBox(height: AppSpacing.gap8),
                    option,
                  ],
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.l10n.groupMembersCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style:
                danger ? AppButtonStyles.destructiveText(dialogContext) : null,
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    try {
      await action();
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.groupMembersGenericError),
        ),
      );
    }
  }

  String _roleLabel(BuildContext context, String role) => switch (role) {
        'owner' => context.l10n.groupMembersRoleOwner,
        'admin' => context.l10n.groupMembersRoleAdmin,
        _ => context.l10n.groupMembersMemberFallback,
      };

  /// Opens the group's link and code so any member can invite people.
  void _openInvite() {
    unawaited(widget.vibrationService.lightImpact());
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ShareCodePage(
        group: widget.group,
        groupService: widget.groupService,
        vibrationService: widget.vibrationService,
        backLabel: context.l10n.groupMembersTitle,
      ),
    ));
  }

  /// Same shape as the Group settings link, so both entries read alike.
  Widget _buildInviteRow() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    return InkWell(
      key: const Key('group_members_invite_row'),
      onTap: _openInvite,
      borderRadius: BorderRadius.circular(AppSpacing.rInset),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.gap16),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppSpacing.rInset),
          border: Border.all(color: appColors.border),
        ),
        child: Row(
          children: [
            Icon(Icons.person_add_alt_1_rounded, color: colorScheme.primary),
            const SizedBox(width: AppSpacing.gap12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.groupMembersInvitePeople,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.gap2),
                  Text(
                    context.l10n.groupMembersShareLinkOrCode,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colorScheme.outline),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupSettingsLink() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.gap20),
      child: InkWell(
        onTap: _openGroupSettings,
        borderRadius: BorderRadius.circular(AppSpacing.rInset),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.gap16),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppSpacing.rInset),
            border: Border.all(color: appColors.border),
          ),
          child: Row(
            children: [
              Icon(Icons.settings_outlined, color: colorScheme.primary),
              const SizedBox(width: AppSpacing.gap12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.groupMembersGroupSettings,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.gap2),
                    Text(
                      context.l10n.groupMembersGroupSettingsDetail,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colorScheme.outline),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openGroupSettings() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditGroupPage(
          group: widget.group,
          groupService: widget.groupService,
          auth: widget.auth,
          vibrationService: widget.vibrationService,
        ),
      ),
    );
  }
}

/// A small badge indicating a member's role. Renders nothing for plain members.
class RoleBadge extends StatelessWidget {
  /// The member's role.
  final String role;

  /// Creates a [RoleBadge].
  const RoleBadge({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    if (role == 'member') return const SizedBox.shrink();
    final colorScheme = Theme.of(context).colorScheme;
    final isOwner = role == 'owner';
    final color = isOwner ? colorScheme.primary : colorScheme.onSurfaceVariant;
    final label = isOwner
        ? context.l10n.groupMembersBadgeOwner
        : context.l10n.groupMembersBadgeAdmin;
    if (Breakpoints.web) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: AppSpacing.gap4,
        ),
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(AppSpacing.rChip),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colorScheme.onPrimaryContainer,
              ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gap6, AppSpacing.gap2, AppSpacing.gap8, AppSpacing.gap2),
      decoration: BoxDecoration(
        color: isOwner
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppSpacing.rPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isOwner ? Icons.workspace_premium : Icons.shield_outlined,
            size: 11,
            color: color,
          ),
          const SizedBox(width: AppSpacing.gap4),
          Text(
            label,
            style:
                Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// The website's ring round a member: solid once read, dashed until then.
class _WebRingPainter extends CustomPainter {
  const _WebRingPainter({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final rect = (Offset.zero & size).deflate(1);
    if (!dashed) {
      canvas.drawOval(rect, paint);
      return;
    }
    const step = 2 * math.pi / 18;
    for (var i = 0; i < 18; i++) {
      canvas.drawArc(rect, i * step, step * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_WebRingPainter old) =>
      old.color != color || old.dashed != dashed;
}

class _NudgeChip extends StatelessWidget {
  const _NudgeChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ActionChip(
      onPressed: onTap,
      avatar: Icon(
        Icons.waving_hand_outlined,
        size: AppSpacing.iconSm,
        color: colorScheme.primary,
      ),
      label: Text(context.l10n.groupMembersNudge),
      labelStyle: Theme.of(context)
          .textTheme
          .labelMedium
          ?.copyWith(color: colorScheme.primary),
      visualDensity: VisualDensity.compact,
      side: BorderSide(color: colorScheme.outlineVariant),
      backgroundColor: colorScheme.surface,
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = danger ? colorScheme.error : colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.gap8),
      child: Material(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(AppSpacing.rInset),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.rInset),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gap16, vertical: AppSpacing.gap16),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: AppSpacing.iconMd,
                  color: danger ? colorScheme.error : colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.gap12),
                Text(
                  label,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MemberAvatar extends StatelessWidget {
  const _MemberAvatar({
    required this.name,
    required this.photoUrl,
    required this.size,
    required this.read,
  });

  final String? name;
  final String? photoUrl;
  final double size;
  final bool read;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    // The website shows an initial, as its other lists of people do.
    final initial = (name?.trim().isNotEmpty ?? false)
        ? name!.trim()[0].toUpperCase()
        : null;
    final Widget fallback = Breakpoints.web && initial != null
        ? Center(
            child: Text(
              initial,
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
          )
        : Icon(Icons.person, color: colorScheme.onSurfaceVariant);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colorScheme.surfaceContainerHighest,
        border: Border.all(
          color: read ? colorScheme.primary : colorScheme.outlineVariant,
          width: read ? 2 : 1,
        ),
      ),
      child: ClipOval(
        child: photoUrl != null
            ? CachedNetworkImage(
                imageUrl: photoUrl!,
                fit: BoxFit.cover,
                placeholder: (context, url) => const Icon(Icons.person),
                errorWidget: (context, url, error) => const Icon(Icons.person),
              )
            : fallback,
      ),
    );
  }
}
