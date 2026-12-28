import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';
import '../models/group.dart';
import '../models/group_call_schedule.dart';
import '../models/group_member_role.dart';
import '../services/app_check_service.dart';
import '../services/call_checkin_service.dart';
import '../services/caller_activity_service.dart';
import '../services/caller_messages.dart';
import '../services/error_logger.dart';
import '../services/group_service.dart';
import '../services/join_code_service.dart';
import '../services/vibration_service.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import 'today_web.dart';

/// Home card shown to the day's caller: today's Reading, an editable
/// ready-made message to copy or share, and a calendar link for their day.
class CallerTodayCard extends StatefulWidget {
  final Group group;
  final CallerSlot slot;
  final DateTime date;
  final List<String> chapters;
  final String uid;
  final GroupService groupService;
  final VibrationService vibrationService;
  final CallerActivityService? activityService;
  final CallCheckinService? callCheckinService;

  /// Overrides the join link resolved from the group's join code.
  final String? appLink;

  /// Overrides the default join-code lookup (for tests).
  final Future<String> Function()? shareLinkProvider;

  final Future<void> Function(String text)? onShare;
  final Future<void> Function(Uri url)? onOpenUrl;
  final Future<void> Function(String text)? onCopy;

  const CallerTodayCard({
    super.key,
    required this.group,
    required this.slot,
    required this.date,
    required this.chapters,
    required this.uid,
    required this.groupService,
    this.vibrationService = const VibrationService(),
    this.activityService,
    this.callCheckinService,
    this.appLink,
    this.shareLinkProvider,
    this.onShare,
    this.onOpenUrl,
    this.onCopy,
  });

  @override
  State<CallerTodayCard> createState() => _CallerTodayCardState();
}

class _CallerTodayCardState extends State<CallerTodayCard> {
  final TextEditingController _messageController = TextEditingController();
  late final CallerActivityService _activity;
  late final CallCheckinService _callCheckin;
  String? _link;
  bool _initialized = false;
  bool _busy = false;
  List<GroupMemberRole> _optedInMembers = const [];
  Set<String> _markedAttendees = {};
  final Set<String> _selectedAttendees = {};
  bool _checkInLoaded = false;
  bool _checkInBusy = false;

  @override
  void initState() {
    super.initState();
    _activity = widget.activityService ??
        CallerActivityService(firestore: widget.groupService.firestore);
    _callCheckin = widget.callCheckinService ?? CallCheckinService();
    unawaited(_activity.recordOpen(
      groupId: widget.group.id,
      uid: widget.uid,
      date: widget.date,
    ));
    if (widget.chapters.isNotEmpty) {
      unawaited(_loadCheckInMembers());
    }
  }

  Future<void> _loadCheckInMembers() async {
    try {
      final members =
          await widget.groupService.membersWithRoles(widget.group.id).first;
      final completions = await widget.groupService
          .memberDailyCompletion(widget.group.id, date: widget.date)
          .first;
      final marked = <String>{
        for (final m in completions)
          if (m.completion >= 1.0 && !m.movedHere) m.uid,
      };
      final eligible =
          members.where((m) => m.uid != widget.uid && m.callerCheckIn).toList();
      if (!mounted) return;
      setState(() {
        _optedInMembers = eligible;
        _markedAttendees = marked;
        _checkInLoaded = true;
      });
    } catch (e, st) {
      unawaited(ErrorLogger.log(e, st));
      if (mounted) {
        setState(() {
          _optedInMembers = const [];
          _checkInLoaded = true;
        });
      }
    }
  }

  Future<void> _submitCallCheckIn() async {
    if (_checkInBusy || _selectedAttendees.isEmpty) return;
    final selected = _selectedAttendees.toList();
    final previousMarked = Set<String>.from(_markedAttendees);
    final previousSelected = Set<String>.from(_selectedAttendees);
    unawaited(widget.vibrationService.lightImpact());
    setState(() {
      _checkInBusy = true;
      _markedAttendees.addAll(selected);
      _selectedAttendees.clear();
    });
    try {
      final result = await _callCheckin.markAttendees(
        groupId: widget.group.id,
        date: widget.date,
        uids: selected,
      );
      if (!mounted) return;
      final confirmed = {...result.marked, ...result.alreadyMarked};
      if (confirmed.isEmpty) {
        setState(() {
          _checkInBusy = false;
          _markedAttendees = previousMarked;
          _selectedAttendees.addAll(previousSelected);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.callerCheckInFailed)),
        );
        return;
      }
      setState(() {
        _checkInBusy = false;
        _markedAttendees = previousMarked..addAll(confirmed);
        _selectedAttendees.addAll(
          selected.where((uid) => result.skipped.contains(uid)),
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.callerCheckInDone(confirmed.length)),
        ),
      );
    } catch (e, st) {
      unawaited(ErrorLogger.log(e, st));
      if (!mounted) return;
      setState(() {
        _checkInBusy = false;
        _markedAttendees = previousMarked;
        _selectedAttendees.addAll(previousSelected);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is AppCheckRefusedException
                ? context.l10n.appCheckErrorMessage
                : context.l10n.callerCheckInFailed,
          ),
        ),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    if (widget.appLink != null) {
      _link = widget.appLink;
      _messageController.text = _messageFor(widget.appLink!);
    } else {
      unawaited(_loadLink());
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadLink() async {
    String link;
    try {
      if (widget.shareLinkProvider != null) {
        link = await widget.shareLinkProvider!.call();
      } else {
        final code = await widget.groupService.joinCodeService
            .ensureGroupCode(widget.group.id);
        link = JoinCodeService.shareLink(code);
      }
    } catch (e, st) {
      unawaited(ErrorLogger.log(e, st));
      link = 'https://shir0o.github.io/bible-read/f/';
    }
    if (!mounted) return;
    setState(() {
      _link = link;
      if (_messageController.text.isEmpty) {
        _messageController.text = _messageFor(link);
      }
    });
  }

  String _readingLabel() {
    if (widget.chapters.isEmpty) return context.l10n.callerNoReadingToday;
    return CallerMessages.readingLine(
      widget.chapters.map(context.bibleRef).toList(),
    );
  }

  String _timeLabel() {
    return MaterialLocalizations.of(context).formatTimeOfDay(
      widget.slot.time,
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
  }

  String _messageFor(String link) {
    final l10n = context.l10n;
    final time = _timeLabel();
    if (widget.chapters.isEmpty) {
      return l10n.callerShareMessageNoReading(widget.group.name, time, link);
    }
    return l10n.callerShareMessage(
      widget.group.name,
      _readingLabel(),
      time,
      link,
    );
  }

  Future<void> _copy() async {
    final text = _messageController.text;
    await _dispatch(
      action: () async {
        if (widget.onCopy != null) {
          await widget.onCopy!(text);
        } else {
          await Clipboard.setData(ClipboardData(text: text));
        }
      },
      record: () => _activity.recordCopy(
        groupId: widget.group.id,
        uid: widget.uid,
        date: widget.date,
      ),
      onSuccess: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.callerCardCopied)),
        );
      },
    );
  }

  Future<void> _share() async {
    final text = _messageController.text;
    await _dispatch(
      action: () async {
        if (widget.onShare != null) {
          await widget.onShare!(text);
        } else {
          await SharePlus.instance.share(ShareParams(text: text));
        }
      },
      record: () => _activity.recordShare(
        groupId: widget.group.id,
        uid: widget.uid,
        date: widget.date,
      ),
    );
  }

  Future<void> _dispatch({
    required Future<void> Function() action,
    required Future<void> Function() record,
    VoidCallback? onSuccess,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    unawaited(widget.vibrationService.lightImpact());
    try {
      await action();
      await record();
      if (!mounted) return;
      onSuccess?.call();
    } catch (e, st) {
      unawaited(ErrorLogger.log(e, st));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.callerCardShareFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openCalendar() async {
    final link = _link ?? '';
    final l10n = context.l10n;
    final url = CallerMessages.calendarUrl(
      title: l10n.callerCalendarTitle(widget.group.name),
      details: l10n.callerCalendarDetails(_readingLabel(), link),
      date: widget.date,
      time: widget.slot.time,
    );
    try {
      if (widget.onOpenUrl != null) {
        await widget.onOpenUrl!(url);
      } else {
        final opened =
            await launchUrl(url, mode: LaunchMode.externalApplication);
        if (!opened) throw StateError('Could not open calendar');
      }
    } catch (e, st) {
      unawaited(ErrorLogger.log(e, st));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.callerCardCalendarFailed)),
      );
    }
  }

  Widget _buildMember(BuildContext context, GroupMemberRole member) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final web = Breakpoints.web;
    return CheckboxListTile(
      key: Key('caller-checkin-member-${member.uid}'),
      contentPadding: web
          ? const EdgeInsets.symmetric(horizontal: AppSpacing.gap6)
          : EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      dense: !web,
      value: _markedAttendees.contains(member.uid) ||
          _selectedAttendees.contains(member.uid),
      onChanged: _checkInBusy || _markedAttendees.contains(member.uid)
          ? null
          : (checked) {
              setState(() {
                if (checked == true) {
                  _selectedAttendees.add(member.uid);
                } else {
                  _selectedAttendees.remove(member.uid);
                }
              });
            },
      title: Text(
        member.name ?? context.l10n.groupMembersMemberFallback,
        overflow: TextOverflow.ellipsis,
        style: web
            ? webText(context, 16, weight: FontWeight.w600, height: 1.3)
            : theme.textTheme.bodyMedium,
      ),
      subtitle: _markedAttendees.contains(member.uid)
          ? Text(
              context.l10n.callerCheckInMarked,
              style: web
                  ? webText(context, 13, color: colorScheme.onSurfaceVariant)
                  : theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
            )
          : null,
    );
  }

  /// The website's card: on a laptop the message sits between its heading and
  /// its buttons, and the check-in below keeps the same three columns.
  Widget _buildWeb(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = AppColors.of(context);
    final l10n = context.l10n;
    final screen = Breakpoints.of(context);
    final laptop = screen == ScreenSize.laptop;
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppSpacing.rField),
    );

    Widget heading(String title, double size, String detail, double gap) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(title,
                  style: webSerifText(context, size, letterSpacing: -0.4)),
            ),
            SizedBox(height: gap),
            Text(
              detail,
              style: webText(
                context,
                size > 20 ? 15 : 14,
                height: 1.5,
                color: colorScheme.onSurface.withValues(alpha: 0.75),
              ),
            ),
          ],
        );

    Widget columns(Widget start, Widget middle, Widget end) => laptop
        ? Row(
            spacing: AppSpacing.gap32,
            children: [
              SizedBox(width: 240, child: start),
              Expanded(child: middle),
              SizedBox(width: 220, child: end),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [start, middle, end],
          );

    /// [children] under each other, or [perRow] beside each other.
    Widget cells(List<Widget> children, int perRow) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.gap8,
          children: [
            for (var i = 0; i < children.length; i += perRow)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.gap8,
                  children: [
                    for (var j = i; j < i + perRow; j++)
                      Expanded(
                        child: j < children.length
                            ? children[j]
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
          ],
        );

    return Material(
      key: const Key('caller-today-card'),
      color: Color.alphaBlend(
        appColors.primarySoft.withValues(alpha: 0.05),
        colorScheme.primaryContainer,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
        side: BorderSide(color: appColors.primaryLine),
      ),
      child: Padding(
        padding: EdgeInsets.all(webCardPadding(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            columns(
              heading(
                l10n.callerCardTitle,
                24,
                l10n.callerCardSubtitle(widget.group.name, _timeLabel()),
                AppSpacing.gap4,
              ),
              Semantics(
                label: l10n.callerCardMessageLabel,
                child: TextField(
                  key: const Key('caller-card-message'),
                  controller: _messageController,
                  minLines: 1,
                  maxLines: null,
                  style: webText(context, 15, height: 1.5),
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.gap16,
                      vertical: 14,
                    ),
                    enabledBorder: OutlineInputBorder(
// token-exempt: no resting border on the tinted card
                      borderRadius: BorderRadius.circular(AppSpacing.rField),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
// token-exempt: the same shape as at rest
                      borderRadius: BorderRadius.circular(AppSpacing.rField),
                      borderSide:
                          BorderSide(color: colorScheme.primary, width: 3),
                    ),
                  ),
                ),
              ),
              cells(
                [
                  WebButton(
                    key: const Key('caller-card-copy'),
                    label: l10n.callerCardCopy,
                    onPressed: _busy ? null : _copy,
                    height: 48,
                  ),
                  WebButton(
                    key: const Key('caller-card-share'),
                    label: l10n.callerCardShare,
                    onPressed: _busy ? null : _share,
                    primary: false,
                    height: 48,
                  ),
                  WebButton(
                    key: const Key('caller-card-calendar'),
                    label: l10n.callerCardCalendar,
                    onPressed: _openCalendar,
                    primary: false,
                    height: 48,
                  ),
                ],
                screen == ScreenSize.tablet ? 3 : 1,
              ),
            ),
            if (widget.chapters.isNotEmpty &&
                _checkInLoaded &&
                _optedInMembers.isNotEmpty) ...[
              SizedBox(height: laptop ? AppSpacing.gap32 : 14),
              Divider(height: 1, color: appColors.primaryLine),
              SizedBox(height: laptop ? AppSpacing.gap20 : 18),
              columns(
                heading(
                  l10n.callerCheckInTitle,
                  20,
                  l10n.callerCheckInSubtitle,
                  AppSpacing.gap6,
                ),
                ListTileTheme.merge(
                  minTileHeight: 56,
                  minVerticalPadding: AppSpacing.gap4,
                  horizontalTitleGap: AppSpacing.gap4,
                  child: cells(
                    [
                      for (final member in _optedInMembers)
                        Material(
                          color: colorScheme.surfaceContainerLowest,
                          shape: cardShape,
                          clipBehavior: Clip.antiAlias,
                          child: Center(child: _buildMember(context, member)),
                        ),
                    ],
                    screen == ScreenSize.phone ? 1 : 3,
                  ),
                ),
                WebButton(
                  key: const Key('caller-checkin-submit'),
                  icon: Icons.check_rounded,
                  label: _selectedAttendees.isEmpty
                      ? l10n.callerCheckInAction
                      : l10n.callerCheckInSubmit(_selectedAttendees.length),
                  onPressed: _checkInBusy || _selectedAttendees.isEmpty
                      ? null
                      : _submitCallCheckIn,
                  height: 48,
                ),
              ),
            ],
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
    final time = _timeLabel();
    final hasReading = widget.chapters.isNotEmpty;
    return Container(
      key: const Key('caller-today-card'),
      padding: const EdgeInsets.all(AppSpacing.gap20),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
        border: Border.all(color: AppColors.of(context).border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.record_voice_over_outlined,
                size: AppSpacing.iconSm,
                color: colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.gap6),
              Expanded(
                child: Text(
                  context.l10n.callerCardTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.gap4),
          Text(
            context.l10n.callerCardSubtitle(widget.group.name, time),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.gap12),
          Text(
            _readingLabel(),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.gap16),
          TextField(
            key: const Key('caller-card-message'),
            controller: _messageController,
            minLines: 2,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: context.l10n.callerCardMessageLabel,
            ),
          ),
          const SizedBox(height: AppSpacing.gap12),
          Wrap(
            spacing: AppSpacing.gap8,
            runSpacing: AppSpacing.gap8,
            children: [
              FilledButton.tonalIcon(
                key: const Key('caller-card-share'),
                onPressed: _busy ? null : _share,
                icon: const Icon(Icons.ios_share, size: 18),
                label: Text(context.l10n.callerCardShare),
              ),
              OutlinedButton.icon(
                key: const Key('caller-card-copy'),
                onPressed: _busy ? null : _copy,
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: Text(context.l10n.callerCardCopy),
              ),
              OutlinedButton.icon(
                key: const Key('caller-card-calendar'),
                onPressed: _openCalendar,
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: Text(context.l10n.callerCardCalendar),
              ),
            ],
          ),
          if (hasReading && _checkInLoaded && _optedInMembers.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.gap20),
            Divider(height: 1, color: AppColors.of(context).border),
            const SizedBox(height: AppSpacing.gap16),
            Text(
              context.l10n.callerCheckInTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: AppSpacing.gap4),
            Text(
              context.l10n.callerCheckInSubtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.gap8),
            for (final member in _optedInMembers)
              Material(
                type: MaterialType.transparency,
                child: _buildMember(context, member),
              ),
            const SizedBox(height: AppSpacing.gap12),
            FilledButton.tonalIcon(
              key: const Key('caller-checkin-submit'),
              onPressed: _checkInBusy || _selectedAttendees.isEmpty
                  ? null
                  : _submitCallCheckIn,
              icon: _checkInBusy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        // token-exempt: button submitting
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline, size: 18),
              label: Text(
                _selectedAttendees.isEmpty
                    ? context.l10n.callerCheckInAction
                    : context.l10n
                        .callerCheckInSubmit(_selectedAttendees.length),
              ),
            ),
          ],
          if (!hasReading) ...[
            const SizedBox(height: AppSpacing.gap8),
            Text(
              context.l10n.callerNoReadingToday,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
