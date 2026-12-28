import 'dart:async';

import '../widgets/common_styles.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../widgets/skeleton_loader.dart';
import '../widgets/skeleton.dart';
import '../models/group.dart';
import '../models/group_schedule.dart';
import '../services/catch_up_engine.dart';
import '../services/error_logger.dart';
import '../services/group_service.dart';
import '../services/vibration_service.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import '../widgets/community/web_page.dart';
import '../widgets/sub_header.dart';
import 'adjust_pace_page.dart';
import 'call_schedule_page.dart';

/// Group settings: name, visibility, Reschedule, and lifecycle actions.
///
/// The plan editor that used to live here is retired. Adjust pace is the
/// personal answer and stays on the Path card; Reschedule is the owner-only
/// group-wide move and lives on this page.
class EditGroupPage extends StatefulWidget {
  final Group group;
  final GroupService groupService;
  final FirebaseAuth auth;
  final VibrationService vibrationService;
  final DateTime Function()? dateProvider;

  const EditGroupPage({
    super.key,
    required this.group,
    required this.groupService,
    required this.auth,
    this.vibrationService = const VibrationService(),
    this.dateProvider,
  });

  @override
  State<EditGroupPage> createState() => _EditGroupPageState();
}

class _EditGroupPageState extends State<EditGroupPage> {
  bool _isLoading = true;
  bool _isSaving = false;

  late bool _isPublic;
  late final TextEditingController _nameController;

  List<GroupSchedule> _schedule = const [];
  Set<String> _completedDateIds = const {};
  int _daysBehind = 0;

  @override
  void initState() {
    super.initState();
    _isPublic = widget.group.isPublic;
    _nameController = TextEditingController(text: widget.group.name);
    _loadData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool get _isOwner => widget.auth.currentUser?.uid == widget.group.ownerUid;

  Future<void> _loadData() async {
    try {
      final schedule =
          await widget.groupService.schedule(widget.group.id).first;
      final uid = widget.auth.currentUser?.uid;
      var completed = <String>{};
      if (uid != null) {
        final progress = await widget.groupService
            .userProgressForGroup(widget.group.id, uid)
            .first;
        completed = progress.entries
            .where((entry) => entry.value > 0)
            .map((entry) => entry.key)
            .toSet();
      }
      final today = widget.dateProvider?.call() ?? DateTime.now();
      final status = CatchUpEngine.forGroupSchedule(
        schedule,
        completed,
        today: today,
      );
      if (mounted) {
        setState(() {
          _schedule = schedule;
          _completedDateIds = completed;
          _daysBehind = status.missedCount;
          _isLoading = false;
        });
      }
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.editGroupLoadFailed)),
        );
      }
    }
  }

  Future<void> _saveChanges() async {
    if (_isSaving || _isOwner == false) return;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.editGroupNameRequired)),
      );
      return;
    }
    setState(() => _isSaving = true);
    unawaited(widget.vibrationService.lightImpact());
    try {
      if (name != widget.group.name) {
        await widget.groupService.updateGroupName(
          groupId: widget.group.id,
          name: name,
        );
      }
      if (_isPublic != widget.group.isPublic) {
        await widget.groupService.updateGroupPublicStatus(
          groupId: widget.group.id,
          isPublic: _isPublic,
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.editGroupSaved)),
        );
        Navigator.pop(context, true);
      }
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.editGroupSaveFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _openReschedule() async {
    if (_isOwner == false) return;
    unawaited(widget.vibrationService.lightImpact());
    final today = widget.dateProvider?.call() ?? DateTime.now();
    await adjustSharedPace(
      context,
      firestore: widget.groupService.firestore,
      groupService: widget.groupService,
      uid: widget.auth.currentUser!.uid,
      groupId: widget.group.id,
      groupName: widget.group.name,
      schedule: _schedule,
      completedDateIds: _completedDateIds,
      daysBehind: _daysBehind,
      today: today,
      vibrationService: widget.vibrationService,
    );
    if (mounted) await _loadData();
  }

  Future<void> _openCallSchedule() async {
    if (_isOwner == false) return;
    unawaited(widget.vibrationService.lightImpact());
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CallSchedulePage(
          group: widget.group,
          groupService: widget.groupService,
          vibrationService: widget.vibrationService,
        ),
      ),
    );
  }

  /// Owner action: deletes the group for all members.
  Future<void> _deleteGroup() async {
    final confirm = await showDialog<bool>(
      context: context,
      barrierColor: AppColors.of(context).scrim,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.editGroupDeleteGroup),
        content: Text(context.l10n.editGroupDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.editGroupCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: AppButtonStyles.destructiveText(context),
            child: Text(context.l10n.editGroupDeleteConfirm),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await widget.groupService.deleteGroup(
          groupId: widget.group.id,
          ownerUid: widget.auth.currentUser!.uid,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.editGroupDeleted)),
          );
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      } catch (e, st) {
        ErrorLogger.log(e, st);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.editGroupDeleteFailed)),
          );
        }
      }
    }
  }

  /// Member action (#776): leaves the group; the group stays intact for
  /// everyone else.
  Future<void> _leaveGroup() async {
    final uid = widget.auth.currentUser?.uid;
    if (uid == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      barrierColor: AppColors.of(context).scrim,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.editGroupLeaveGroup),
        content: Text(context.l10n.editGroupLeaveBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.editGroupCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: AppButtonStyles.destructiveText(context),
            child: Text(context.l10n.editGroupLeaveConfirm),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await widget.groupService.leaveGroup(
          groupId: widget.group.id,
          uid: uid,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.editGroupLeft)),
          );
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      } catch (e, st) {
        ErrorLogger.log(e, st);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.editGroupLeaveFailed)),
          );
        }
      }
    }
  }

  /// The website's layout: the settings and schedule, with leaving or
  /// deleting beside them.
  Widget _buildWeb(BuildContext context) {
    final l10n = context.l10n;
    return WebSubPage(
      backLabel: l10n.groupMembersTitle,
      title: l10n.editGroupTitle,
      sideWidth: null,
      side: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WebSectionLabel(l10n.editGroupSectionManage),
          WebRows(
            children: [
              if (_isOwner)
                WebLinkRow(
                  title: l10n.editGroupDeleteGroup,
                  detail: l10n.webGroupDeleteDetail,
                  danger: true,
                  onTap: _deleteGroup,
                )
              else
                WebLinkRow(
                  title: l10n.editGroupLeaveGroup,
                  detail: l10n.webGroupLeaveDetail,
                  onTap: _leaveGroup,
                ),
            ],
          ),
        ],
      ),
      child: SkeletonLoader(
        loading: _isLoading,
        skeleton: const WebCard(
          padding: EdgeInsets.all(AppSpacing.gap20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Skeleton(height: 54, radius: AppSpacing.rField),
              SizedBox(height: AppSpacing.gap16),
              Skeleton(height: 56, radius: AppSpacing.rInset),
              SizedBox(height: AppSpacing.gap16),
              Skeleton(height: 54, radius: AppSpacing.rButton),
            ],
          ),
        ),
        child: _isLoading ? const SizedBox.shrink() : _buildWebForm(context),
      ),
    );
  }

  Widget _buildWebForm(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final divider = Divider(height: 1, color: AppColors.of(context).border);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WebCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSpacing.gap20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ExcludeSemantics(
                      child: Text(
                        l10n.editGroupNameLabel,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.gap8),
                    Semantics(
                      label: l10n.editGroupNameLabel,
                      child: TextField(
                        key: const Key('group-settings-name'),
                        controller: _nameController,
                        enabled: _isOwner,
                        textInputAction: TextInputAction.done,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: 17,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              divider,
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gap20,
                  vertical: AppSpacing.gap4,
                ),
                title: Text(
                  l10n.editGroupPublicTitle,
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(
                  l10n.editGroupPublicDetail,
                  style: theme.textTheme.bodyMedium,
                ),
                value: _isPublic,
                onChanged: _isOwner
                    ? (value) => setState(() => _isPublic = value)
                    : null,
              ),
              if (_isOwner) ...[
                divider,
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.gap20,
                    vertical: AppSpacing.gap16,
                  ),
                  child: FilledButton(
                    key: const Key('group-settings-save'),
                    style: WebButtons.filled(context),
                    onPressed: _isSaving ? null : _saveChanges,
                    child: Text(_isSaving
                        ? l10n.editGroupSaving
                        : l10n.editGroupSaveChanges),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_isOwner) ...[
          const SizedBox(height: AppSpacing.gap32),
          WebSectionLabel(l10n.editGroupSectionSchedule),
          WebRows(
            children: [
              WebLinkRow(
                title: l10n.editGroupReschedule,
                detail: l10n.editGroupRescheduleDetail,
                onTap: _openReschedule,
              ),
              WebLinkRow(
                key: const Key('edit-group-call-schedule'),
                title: l10n.editGroupCallSchedule,
                detail: l10n.editGroupCallScheduleDetail,
                onTap: _openCallSchedule,
              ),
            ],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.web) return _buildWeb(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SubHeader(
              title: context.l10n.editGroupTitle,
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: SkeletonLoader(
                loading: _isLoading,
                skeleton: _buildSkeleton(context),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.gap16, AppSpacing.gap8, AppSpacing.gap16, 120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sectionTitle(
                          context, context.l10n.editGroupSectionSettings),
                      const SizedBox(height: AppSpacing.gap8),
                      TextField(
                        key: const Key('group-settings-name'),
                        controller: _nameController,
                        enabled: _isOwner,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: context.l10n.editGroupNameLabel,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap16),
                      _publicCard(context),
                      if (_isOwner) ...[
                        const SizedBox(height: AppSpacing.gap24),
                        _sectionTitle(
                            context, context.l10n.editGroupSectionSchedule),
                        const SizedBox(height: AppSpacing.gap8),
                        _rescheduleTile(context),
                        const SizedBox(height: AppSpacing.gap12),
                        _callScheduleTile(context),
                      ],
                      const SizedBox(height: AppSpacing.gap32),
                      _sectionTitle(
                          context, context.l10n.editGroupSectionManage),
                      const SizedBox(height: AppSpacing.gap8),
                      if (_isOwner) ...[
                        _lifecycleButton(
                          context,
                          icon: Icons.delete_outline,
                          label: context.l10n.editGroupDeleteGroup,
                          onPressed: _deleteGroup,
                          destructive: true,
                        ),
                      ] else ...[
                        _lifecycleButton(
                          context,
                          icon: Icons.logout,
                          label: context.l10n.editGroupLeaveGroup,
                          onPressed: _leaveGroup,
                          destructive: true,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _isOwner ? _saveBar(context) : null,
    );
  }

  /// Placeholder shaped like the settings form; section titles stay visible.
  Widget _buildSkeleton(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gap16, AppSpacing.gap8, AppSpacing.gap16, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle(context, context.l10n.editGroupSectionSettings),
          const SizedBox(height: AppSpacing.gap8),
          const Skeleton(height: 56, radius: AppSpacing.rField),
          const SizedBox(height: AppSpacing.gap16),
          const Skeleton(height: 84, radius: AppSpacing.rInset),
          if (_isOwner) ...[
            const SizedBox(height: AppSpacing.gap24),
            _sectionTitle(context, context.l10n.editGroupSectionSchedule),
            const SizedBox(height: AppSpacing.gap8),
            const Skeleton(height: 64, radius: AppSpacing.rInset),
          ],
          const SizedBox(height: AppSpacing.gap32),
          _sectionTitle(context, context.l10n.editGroupSectionManage),
          const SizedBox(height: AppSpacing.gap8),
          const Skeleton(
              height: AppSpacing.buttonHeight, radius: AppSpacing.rButton),
          const SizedBox(height: AppSpacing.gap12),
          const Skeleton(
              height: AppSpacing.buttonHeight, radius: AppSpacing.rButton),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Text(
      title,
      style: theme.textTheme.titleMedium?.copyWith(
        color: theme.colorScheme.primary,
        letterSpacing: -0.2,
      ),
    );
  }

  Widget _publicCard(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.gap20),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.3),
        ),
        borderRadius: BorderRadius.circular(AppSpacing.rInset),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.editGroupPublicTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.gap4),
                Text(
                  context.l10n.editGroupPublicDetail,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _isPublic,
            activeTrackColor: colorScheme.primary,
            onChanged:
                _isOwner ? (value) => setState(() => _isPublic = value) : null,
          ),
        ],
      ),
    );
  }

  Widget _rescheduleTile(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    return InkWell(
      onTap: _openReschedule,
      borderRadius: BorderRadius.circular(AppSpacing.rInset),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.gap16),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          border: Border.all(color: appColors.border),
          borderRadius: BorderRadius.circular(AppSpacing.rInset),
        ),
        child: Row(
          children: [
            Icon(Icons.edit_calendar, color: colorScheme.primary),
            const SizedBox(width: AppSpacing.gap12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.editGroupReschedule,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.gap4),
                  Text(
                    context.l10n.editGroupRescheduleDetail,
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

  Widget _callScheduleTile(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    return InkWell(
      key: const Key('edit-group-call-schedule'),
      onTap: _openCallSchedule,
      borderRadius: BorderRadius.circular(AppSpacing.rInset),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.gap16),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          border: Border.all(color: appColors.border),
          borderRadius: BorderRadius.circular(AppSpacing.rInset),
        ),
        child: Row(
          children: [
            Icon(Icons.record_voice_over_outlined, color: colorScheme.primary),
            const SizedBox(width: AppSpacing.gap12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.editGroupCallSchedule,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.gap4),
                  Text(
                    context.l10n.editGroupCallScheduleDetail,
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

  Widget _lifecycleButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    bool destructive = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = destructive ? colorScheme.error : colorScheme.tertiary;
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, color: color),
        label: Text(label, style: TextStyle(color: color)),
        style: AppButtonStyles.outlinedTone(color),
      ),
    );
  }

  Widget _saveBar(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(
          top: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(AppSpacing.gap16, AppSpacing.gap12,
          AppSpacing.gap16, AppSpacing.gap20),
      child: FilledButton(
        key: const Key('group-settings-save'),
        onPressed: _isSaving ? null : _saveChanges,
        child: Text(_isSaving
            ? context.l10n.editGroupSaving
            : context.l10n.editGroupSaveChanges),
      ),
    );
  }
}
