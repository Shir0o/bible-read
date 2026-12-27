import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../theme/app_theme.dart';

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
    return Material(
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.rInset),
        side: BorderSide(color: colorScheme.outlineVariant, width: 0.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        key: const Key('group-members-caller-checkin'),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gap12,
          vertical: AppSpacing.gap4,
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

  @override
  Widget build(BuildContext context) {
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

  Widget _buildRoster(
    List<GroupMemberRole> roster,
    Map<String, double> readByUid,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final myRole = _myRole(roster);
    final readCount =
        roster.where((m) => (readByUid[m.uid] ?? 0) >= 1.0).length;

    // Sort: roles already sorted by service; pull "me" to the top within rank.
    final sorted = [...roster]..sort((a, b) {
        final byRole = a.roleRank.compareTo(b.roleRank);
        if (byRole != 0) return byRole;
        if (a.uid == _myUid) return -1;
        if (b.uid == _myUid) return 1;
        return 0;
      });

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
    final canManage = myRole == 'owner' || myRole == 'admin';
    // Admins can only manage plain members; owner can manage anyone but self.
    final manageable =
        canManage && !isMe && !(myRole == 'admin' && member.role != 'member');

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
    final ok = await _confirm(
      title: l10n.groupMembersRemoveTitle,
      body: l10n
          .groupMembersRemoveBody(member.name ?? l10n.groupMembersThisMember),
      confirmLabel: l10n.groupMembersRemoveConfirm,
      danger: true,
    );
    if (ok != true) return;
    await _run(
      () => widget.groupService.kickMember(
        groupId: widget.group.id,
        uid: member.uid,
      ),
    );
  }

  Future<bool?> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
    bool danger = false,
  }) {
    return showDialog<bool>(
      context: context,
      barrierColor: AppColors.of(context).scrim,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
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
            isOwner
                ? context.l10n.groupMembersBadgeOwner
                : context.l10n.groupMembersBadgeAdmin,
            style:
                Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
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
            : Icon(Icons.person, color: colorScheme.onSurfaceVariant),
      ),
    );
  }
}
