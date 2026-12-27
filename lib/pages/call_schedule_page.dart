import 'dart:async';

import 'package:flutter/material.dart';
import '../l10n/l10n.dart';
import '../models/group.dart';
import '../models/group_call_schedule.dart';
import '../models/group_member_role.dart';
import '../services/error_logger.dart';
import '../services/group_service.dart';
import '../services/vibration_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_styles.dart';
import '../widgets/skeleton.dart';
import '../widgets/skeleton_loader.dart';
import '../widgets/sub_header.dart';

/// Owner-only roster editor: a call time and caller for each weekday.
class CallSchedulePage extends StatefulWidget {
  final Group group;
  final GroupService groupService;
  final VibrationService vibrationService;

  const CallSchedulePage({
    super.key,
    required this.group,
    required this.groupService,
    this.vibrationService = const VibrationService(),
  });

  @override
  State<CallSchedulePage> createState() => _CallSchedulePageState();
}

class _CallSchedulePageState extends State<CallSchedulePage> {
  static const TimeOfDay _defaultTime = TimeOfDay(hour: 19, minute: 0);

  final Map<int, TimeOfDay> _times = {};
  final Map<int, String?> _callers = {};
  bool _saving = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadSchedule();
  }

  Future<void> _loadSchedule() async {
    GroupCallSchedule schedule = GroupCallSchedule.empty;
    try {
      schedule = await widget.groupService.fetchCallSchedule(widget.group.id);
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }
    if (!mounted) return;
    setState(() {
      for (var weekday = DateTime.monday;
          weekday <= DateTime.sunday;
          weekday++) {
        final slot = schedule.slotForWeekday(weekday);
        _times[weekday] = slot?.time ?? _defaultTime;
        _callers[weekday] = slot?.callerUid;
      }
      _loaded = true;
    });
  }

  GroupCallSchedule get _schedule {
    final slots = <int, CallerSlot>{};
    for (final entry in _callers.entries) {
      final callerUid = entry.value;
      if (callerUid == null || callerUid.isEmpty) continue;
      slots[entry.key] = CallerSlot(
        time: _times[entry.key] ?? _defaultTime,
        callerUid: callerUid,
      );
    }
    return GroupCallSchedule(slots: slots);
  }

  Future<void> _pickTime(int weekday) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _times[weekday] ?? _defaultTime,
    );
    if (picked == null || !mounted) return;
    unawaited(widget.vibrationService.lightImpact());
    setState(() => _times[weekday] = picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    unawaited(widget.vibrationService.lightImpact());
    try {
      await widget.groupService.updateCallSchedule(
        groupId: widget.group.id,
        schedule: _schedule,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.callScheduleSaved)),
      );
      Navigator.of(context).pop(true);
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.callScheduleSaveFailed)),
      );
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            SubHeader(
              title: context.l10n.callScheduleTitle,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: StreamBuilder<List<GroupMemberRole>>(
                stream: widget.groupService.membersWithRoles(widget.group.id),
                builder: (context, membersSnap) {
                  if (membersSnap.hasError) {
                    return Center(
                      child: Text(context.l10n.callScheduleMembersLoadFailed),
                    );
                  }
                  final members = membersSnap.data;
                  return SkeletonLoader(
                    loading: members == null || !_loaded,
                    skeleton: _buildSkeleton(context),
                    child: members == null || !_loaded
                        ? const SizedBox.shrink()
                        : Container(
                            decoration: CommonStyles.backgroundDecoration(
                              colorScheme,
                            ),
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.gap16,
                                AppSpacing.gap8,
                                AppSpacing.gap16,
                                AppSpacing.gap24,
                              ),
                              children: [
                                Text(
                                  context.l10n.callScheduleIntro,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.gap16),
                                for (var weekday = DateTime.monday;
                                    weekday <= DateTime.sunday;
                                    weekday++)
                                  _weekdayRow(context, weekday, members),
                              ],
                            ),
                          ),
                  );
                },
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: colorScheme.surface,
                border: Border(
                  top: BorderSide(color: colorScheme.outlineVariant),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gap16,
                AppSpacing.gap12,
                AppSpacing.gap16,
                AppSpacing.gap20,
              ),
              child: FilledButton(
                key: const Key('call-schedule-save'),
                onPressed: _saving || !_loaded ? null : _save,
                child: Text(context.l10n.callScheduleSave),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSkeleton(BuildContext context) {
    return Container(
      decoration:
          CommonStyles.backgroundDecoration(Theme.of(context).colorScheme),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gap16,
        AppSpacing.gap8,
        AppSpacing.gap16,
        AppSpacing.gap24,
      ),
      child: ListView(
        children: [
          const Skeleton(height: 48, radius: AppSpacing.rInset),
          const SizedBox(height: AppSpacing.gap16),
          for (var i = 0; i < 5; i++) ...[
            const Skeleton(height: 116, radius: AppSpacing.rInset),
            const SizedBox(height: AppSpacing.gap12),
          ],
        ],
      ),
    );
  }

  Widget _weekdayRow(
    BuildContext context,
    int weekday,
    List<GroupMemberRole> members,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final weekdayName = switch (weekday) {
      DateTime.monday => context.l10n.callScheduleWeekdayMonday,
      DateTime.tuesday => context.l10n.callScheduleWeekdayTuesday,
      DateTime.wednesday => context.l10n.callScheduleWeekdayWednesday,
      DateTime.thursday => context.l10n.callScheduleWeekdayThursday,
      DateTime.friday => context.l10n.callScheduleWeekdayFriday,
      DateTime.saturday => context.l10n.callScheduleWeekdaySaturday,
      _ => context.l10n.callScheduleWeekdaySunday,
    };
    final time = _times[weekday] ?? _defaultTime;
    final selectedCaller = _callers[weekday];
    final validCaller =
        members.any((m) => m.uid == selectedCaller) ? selectedCaller : null;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.gap12),
      padding: const EdgeInsets.all(AppSpacing.gap16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.rInset),
        border: Border.all(color: AppColors.of(context).border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(weekdayName, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.gap12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  key: Key('call-schedule-caller-$weekday'),
                  initialValue: validCaller,
                  decoration: InputDecoration(
                    labelText: context.l10n.callScheduleCallerLabel,
                    isDense: true,
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(context.l10n.callScheduleNoCaller),
                    ),
                    for (final member in members)
                      DropdownMenuItem<String?>(
                        value: member.uid,
                        child: Text(member.name ?? member.uid,
                            overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (value) {
                    setState(() => _callers[weekday] = value);
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.gap12),
              OutlinedButton.icon(
                key: Key('call-schedule-time-$weekday'),
                onPressed: () => _pickTime(weekday),
                icon: const Icon(Icons.schedule, size: 18),
                label: Text(
                  MaterialLocalizations.of(context).formatTimeOfDay(
                    time,
                    alwaysUse24HourFormat:
                        MediaQuery.alwaysUse24HourFormatOf(context),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
