import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../l10n/bible_books.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';

import '../models/group.dart';
import '../models/group_plan_config.dart';
import '../models/reading_plan.dart';
import '../models/reading_plan_progress.dart';
import '../models/schedule_mode.dart';
import '../services/group_service.dart';
import '../services/plan_generator.dart';
import '../services/reading_plan_service.dart';
import '../services/reference_parser.dart';
import '../services/schedule_generator.dart';
import '../services/vibration_service.dart';
import '../widgets/animated_action_button.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/book_picker_sheet.dart';
import '../widgets/common_styles.dart';
import '../widgets/focus_ring_ink_well.dart';
import '../widgets/plan_day_list.dart';
import '../widgets/sub_header.dart';
import '../widgets/web_page_parts.dart';
import '../services/nudge_service.dart';
import 'group_members_page.dart';
import 'plan_detail_page.dart';
import 'share_code_page.dart';

/// Who a new plan is for. Answered as a field inside the creation flow
/// (#809), not as a fork before it begins.
enum PlanAudience { solo, group }

enum _PlanGoalMethod { endDate, chaptersPerDay }

/// One radio choice in the form.
typedef _Choice = ({
  String title,
  String subtitle,
  bool selected,
  VoidCallback onTap,
});

class CreatePlanPage extends StatefulWidget {
  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final VibrationService vibrationService;

  /// When set, the page edits this existing plan in place instead of creating a
  /// new one: the form pre-fills from the plan's saved configuration and the
  /// CTA becomes "Save changes". Requires [editingProgress] for the start date.
  final ReadingPlan? editingPlan;

  /// The progress record for [editingPlan], used to anchor the schedule to the
  /// plan's original start date so editing doesn't shift existing days.
  final UserPlanProgress? editingProgress;

  /// Service used when the reader chooses to read with a group: the same flow
  /// creates the Group and its shared plan together. Optional so existing
  /// callers and tests that never touch the group branch keep working.
  final GroupService? groupService;

  /// Which audience the form opens on. "Create a group" entry points open it
  /// on [PlanAudience.group].
  final PlanAudience initialAudience;

  /// What a suggested plan starts the form with: a reading method, or a set of
  /// books, and a length in days.
  final PlanType? initialType;
  final List<String>? initialBooks;
  final int? initialLengthDays;

  const CreatePlanPage({
    super.key,
    required this.firestore,
    required this.auth,
    this.vibrationService = const VibrationService(),
    this.editingPlan,
    this.editingProgress,
    this.groupService,
    this.initialAudience = PlanAudience.solo,
    this.initialType,
    this.initialBooks,
    this.initialLengthDays,
  });

  @override
  State<CreatePlanPage> createState() => _CreatePlanPageState();
}

class _CreatePlanPageState extends State<CreatePlanPage> {
  final _titleController = TextEditingController();
  final _scrollController = ScrollController();
  PlanType _selectedType = PlanType.sequential;
  int _years = 1;
  DateTime _startDate = DateTime.now();
  DateTime? _endDate;
  final Set<int> _readingDays = {
    1,
    2,
    3,
    4,
    5,
    6,
  }; // 1 = Mon, 6 = Sat (no Sun default)
  final Set<String> _selectedBooks = Set.from(ReferenceParser.allBooks);
  int? _customChaptersPerDay;
  _PlanGoalMethod _goalMethod = _PlanGoalMethod.endDate;
  late PlanAudience _audience = widget.initialAudience;
  bool _isCreating = false;
  bool _isCustomPlanExpanded = false;

  bool get _isEditing => widget.editingPlan != null;

  @override
  void initState() {
    super.initState();
    final plan = widget.editingPlan;
    if (plan == null) {
      _selectedType = widget.initialType ?? _selectedType;
      if (widget.initialBooks case final books?) {
        _isCustomPlanExpanded = true;
        _applyBooks(books);
      }
      if (widget.initialLengthDays case final days?) _applyLength(days);
      return;
    }

    // Pre-fill from the plan being edited so the form mirrors its current
    // configuration. Anchor the start date to the existing progress so the
    // regenerated schedule lines up with what the user has already read.
    _titleController.text = plan.title;
    _startDate = widget.editingProgress?.startDate ?? _startDate;

    final config = plan.config;
    if (config != null) {
      _selectedType = PlanType.values.firstWhere(
        (t) => t.name == config['type'],
        orElse: () => _selectedType,
      );
      _years = (config['years'] as num?)?.toInt() ?? _years;
      final end = config['endDate'] as String?;
      _endDate = end != null ? DateTime.tryParse(end) : null;
      _goalMethod = _PlanGoalMethod.values.firstWhere(
        (m) => m.name == config['goalMethod'],
        orElse: () => _goalMethod,
      );
      _customChaptersPerDay = (config['customChaptersPerDay'] as num?)?.toInt();
      final days = (config['readingDays'] as List?)?.cast<num>();
      if (days != null && days.isNotEmpty) {
        _readingDays
          ..clear()
          ..addAll(days.map((d) => d.toInt()));
      }
      final books = (config['selectedBooks'] as List?)?.cast<String>();
      if (books != null) {
        _selectedBooks
          ..clear()
          ..addAll(books);
      }
      // A sequential plan with a daily amount or a subset of books was made
      // through "Choose books"; reopen it there. An end date is a Length.
      _isCustomPlanExpanded = _selectedType == PlanType.sequential &&
          (_goalMethod != _PlanGoalMethod.endDate ||
              _selectedBooks.length != ReferenceParser.allBooks.length);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Snapshot of the current form configuration, persisted on the plan so the
  /// edit flow can faithfully re-populate this screen later.
  Map<String, dynamic> _buildConfig() => {
        'type': _selectedType.name,
        'years': _years > 0 ? _years : 1,
        'endDate': _goalMethod == _PlanGoalMethod.endDate
            ? _endDate?.toIso8601String()
            : null,
        'goalMethod': _goalMethod.name,
        'customChaptersPerDay': _goalMethod == _PlanGoalMethod.chaptersPerDay
            ? _customChaptersPerDay
            : null,
        'readingDays': _readingDays.toList()..sort(),
        'selectedBooks':
            _selectedBooks.length == ReferenceParser.allBooks.length
                ? null
                : _selectedBooks.toList(),
      };

  /// The books the current form configuration reads through, in Bible order.
  List<String> _plannedChapters() {
    final books = ReferenceParser.allBooks;
    switch (_selectedType) {
      case PlanType.otOnly:
        return books.take(39).toList();
      case PlanType.ntOnly:
        return books.skip(39).toList();
      case PlanType.sequential:
      case PlanType.portions:
      case PlanType.threeOldOneNew:
        if (_selectedBooks.length == books.length) return books;
        return books.where(_selectedBooks.contains).toList();
    }
  }

  /// The group-shape draft equivalent of the current solo configuration, used
  /// when the reader chooses "With a group": the group's shared schedule is
  /// generated by [ScheduleGenerator] from a [GroupPlanDraft], so the solo
  /// configuration is translated into one.
  GroupPlanDraft _buildGroupDraft() {
    final start = DateTime(_startDate.year, _startDate.month, _startDate.day);
    final books = _plannedChapters();
    final startRef = books.isEmpty ? '' : '${books.first} 1';

    const weekdaysAll = [1, 2, 3, 4, 5, 6, 7];
    final readingEveryDay = _readingDays.length == 7;

    switch (_goalMethod) {
      case _PlanGoalMethod.endDate:
        if (_endDate != null && readingEveryDay) {
          // End-date mode with daily readings maps directly.
          return GroupPlanDraft(
            books: books,
            startRef: startRef,
            mode: ScheduleMode.endDate,
            chaptersPerDay: null,
            startDate: start,
            endDate: DateTime(
              _endDate!.year,
              _endDate!.month,
              _endDate!.day,
            ),
            weekdays: weekdaysAll,
            bookBoundary: false,
            dayOverrides: const <int, int>{},
          );
        }
        final spanDays = _endDate == null
            ? _years * 365
            : _endDate!.difference(start).inDays + 1;
        final activeDays = readingEveryDay
            ? spanDays
            : (spanDays * _readingDays.length / 7).ceil();
        final totalChapters = books.fold<int>(
          0,
          (total, book) => total + (ReferenceParser.chapterCount(book) ?? 0),
        );
        return GroupPlanDraft(
          books: books,
          startRef: startRef,
          mode: ScheduleMode.chaptersPerDay,
          chaptersPerDay: activeDays > 0
              ? (totalChapters / activeDays).ceil().clamp(1, 12)
              : 2,
          startDate: start,
          endDate: null,
          weekdays: _readingDays.toList()..sort(),
          bookBoundary: false,
          dayOverrides: const <int, int>{},
        );
      case _PlanGoalMethod.chaptersPerDay:
        return GroupPlanDraft(
          books: books,
          startRef: startRef,
          mode: ScheduleMode.chaptersPerDay,
          chaptersPerDay: (_customChaptersPerDay ?? 2).clamp(1, 12),
          startDate: start,
          endDate: null,
          weekdays: _readingDays.toList()..sort(),
          bookBoundary: false,
          dayOverrides: const <int, int>{},
        );
    }
  }

  void _toggleDay(int day) {
    setState(() {
      if (_readingDays.contains(day)) {
        if (_readingDays.length > 1) {
          // Prevent unselecting all
          _readingDays.remove(day);
        }
      } else {
        _readingDays.add(day);
      }
    });
  }

  Future<void> _selectDate(BuildContext context, bool isStart) async {
    final initialDate = isStart
        ? _startDate
        : (_endDate ?? DateTime.now().add(const Duration(days: 365)));
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: isStart
          ? DateTime.now().subtract(const Duration(days: 365))
          : _startDate.add(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  surfaceContainerHigh: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHigh,
                ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          if (_endDate != null && _endDate!.isBefore(_startDate)) {
            _endDate = _startDate.add(const Duration(days: 1));
          }
        } else {
          _endDate = picked;
          _years = 0; // Reset years if custom end date
        }
      });
    }
  }

  /// Asks where day one begins, reusing the shared plan's chapter picker. A
  /// solo plan may instead count the chapters before it as read (ADR-0005).
  /// Replaces the picked books.
  void _applyBooks(List<String> books) {
    _selectedBooks
      ..clear()
      ..addAll(books);
  }

  Future<void> _changeBooks() async {
    unawaited(widget.vibrationService.lightImpact());
    final picked = await showBookPickerSheet(
      context,
      selected: _selectedBooks,
      vibrationService: widget.vibrationService,
    );
    if (picked != null && mounted) setState(() => _applyBooks(picked));
  }

  Future<void> _createPlan() async {
    final user = widget.auth.currentUser;
    if (user == null) return;

    if (_titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_audience == PlanAudience.group
              ? context.l10n.createPlanNameGroupPrompt
              : context.l10n.createPlanEnterTitlePrompt),
        ),
      );
      return;
    }

    setState(() => _isCreating = true);

    try {
      final planService = ReadingPlanService(firestore: widget.firestore);

      // Edit: rewrite the existing plan in place, preserving its progress.
      if (_isEditing) {
        final updated = _buildPlan(id: widget.editingPlan!.id);
        await planService.updateCustomPlan(user.uid, updated);
        if (!mounted) return;
        Navigator.pop(context, true);
        return;
      }

      if (_audience == PlanAudience.group) {
        await _createSharedPlan(user.uid);
        return;
      }

      final plan = _buildPlan(id: '');
      final planId = await planService.saveCustomPlan(user.uid, plan);

      // Auto-start the plan.
      await planService.startPlan(user.uid, planId, startDate: _startDate);

      if (!mounted) return;

      // Navigate to detail page
      final savedPlan = await planService.getPlanById(planId, userId: user.uid);
      if (!mounted) return;
      if (savedPlan != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => PlanDetailPage(
              plan: savedPlan,
              firestore: widget.firestore,
              auth: widget.auth,
            ),
          ),
        );
      } else {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditing
                  ? context.l10n.createPlanErrorSaving('$e')
                  : context.l10n.createPlanErrorCreating('$e'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCreating = false);
      }
    }
  }

  /// The "With a group" branch: creates the Group and the shared plan
  /// together in this flow, then lands the reader in it (#809).
  Future<void> _createSharedPlan(String uid) async {
    final groupService = widget.groupService ?? GroupService();
    final name = _titleController.text.trim();
    final draft = _buildGroupDraft();
    final generated = ScheduleGenerator.planFromDraft(draft);

    final groupId = await groupService.createGroup(
      ownerUid: uid,
      name: name,
    );
    await groupService.updateScheduleBatch(
      groupId: groupId,
      schedules: generated.days,
    );
    await groupService.updatePlanConfig(groupId: groupId, config: draft);

    if (!mounted) return;

    final group = Group(
      id: groupId,
      name: name,
      ownerUid: uid,
      memberCount: 1,
      planConfig: draft,
    );

    // The creation pages replace themselves with a detail page on success, so
    // the hub reloads when this route eventually pops (see PlansHub._enroll).
    // A new group first offers its invite, then lands in the group.
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (inviteContext) => ShareCodePage(
          group: group,
          groupService: groupService,
          vibrationService: widget.vibrationService,
          onDone: () => Navigator.pushReplacement(
            inviteContext,
            MaterialPageRoute(
              builder: (_) => GroupMembersPage(
                group: group,
                groupService: groupService,
                nudgeService: NudgeService(firestore: widget.firestore),
                auth: widget.auth,
                vibrationService: widget.vibrationService,
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<DateTime> _scheduleDates(int count, {DateTime? from}) {
    final dates = <DateTime>[];
    if (count <= 0) return dates;
    final start = from ?? _startDate;
    var cursor = DateTime(start.year, start.month, start.day);
    while (dates.length < count) {
      if (_readingDays.contains(cursor.weekday)) {
        dates.add(cursor);
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return dates;
  }

  void _showFullSchedule(BuildContext context, ReadingPlan plan) {
    final colorScheme = Theme.of(context).colorScheme;
    final dates = _scheduleDates(plan.schedule.length);
    showAppSheet<void>(
      context: context,
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.hPadding,
                      AppSpacing.gap16, AppSpacing.hPadding, AppSpacing.gap12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      context.l10n.createPlanFullScheduleTitle,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(AppSpacing.gap16, 0,
                        AppSpacing.gap16, AppSpacing.gap24),
                    itemCount: plan.schedule.length,
                    itemBuilder: (context, index) {
                      final day = plan.schedule[index];
                      final date = index < dates.length
                          ? dates[index]
                          : _startDate.add(Duration(days: day.day - 1));
                      return Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.gap8),
                        padding: const EdgeInsets.all(AppSpacing.gap12),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainer,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.rInset),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 64,
                              child: Text(
                                formatPlanDateShort(
                                    date, planDateLocale(context)),
                                key: Key('create_plan_schedule_date_$index'),
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.gap8),
                            Expanded(
                              child: Text(
                                day.readings.map(context.bibleRef).join(', '),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Generates the plan from the current configuration. Shared by [_createPlan]
  /// and the live preview so they never diverge.
  ReadingPlan _buildPlan({required String id}) {
    final title = _titleController.text.trim();
    final plan = PlanGenerator.generatePlan(
      id: id,
      title: title.isEmpty
          ? context.l10n.createPlanPreviewTitle
          : _capitalizeWords(title),
      description: _generateDescription(),
      type: _selectedType,
      years: _years > 0 ? _years : 1, // Default to 1 if not set
      startDate: _startDate,
      endDate: _goalMethod == _PlanGoalMethod.endDate ? _endDate : null,
      readingDays: _readingDays.toList(),
      selectedBooks: _selectedBooks.length == ReferenceParser.allBooks.length
          ? null
          : _selectedBooks.toList(),
      customChaptersPerDay: _goalMethod == _PlanGoalMethod.chaptersPerDay
          ? _customChaptersPerDay
          : null,
    );
    return plan.copyWith(config: _buildConfig());
  }

  /// Builds a live preview plan, returning null if the current configuration
  /// can't yet produce a schedule (e.g. no books selected mid-edit).
  ReadingPlan? _previewPlan() {
    try {
      final plan = _buildPlan(id: 'preview');
      return plan.schedule.isEmpty ? null : plan;
    } catch (_) {
      return null;
    }
  }

  String _capitalizeWords(String input) {
    if (input.isEmpty) return input;
    return input.split(' ').map((word) {
      if (word.isEmpty) return word;
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join(' ');
  }

  String _generateDescription() {
    switch (_selectedType) {
      case PlanType.sequential:
        return context.l10n.createPlanDescriptionSequential;
      case PlanType.portions:
        return context.l10n.createPlanDescriptionPortions;
      case PlanType.threeOldOneNew:
        return context.l10n.createPlanDescriptionThreeOldOneNew;
      case PlanType.otOnly:
        return context.l10n.createPlanDescriptionOldTestament;
      case PlanType.ntOnly:
        return context.l10n.createPlanDescriptionNewTestament;
    }
  }

  /// `Wed, Oct 21`, with the year when it is not this one.
  String _formatDate(DateTime date) {
    final locale = planDateLocale(context);
    return date.year == DateTime.now().year
        ? formatPlanDate(date, locale)
        : formatPlanDateWithYear(date, locale);
  }

  String get _startDateLabel {
    final now = DateTime.now();
    final isToday = _startDate.year == now.year &&
        _startDate.month == now.month &&
        _startDate.day == now.day;
    return isToday
        ? context.l10n.createPlanStartToday(
            formatPlanDateShort(_startDate, planDateLocale(context)))
        : _formatDate(_startDate);
  }

  /// Lengths the Length stepper moves between. Whole years keep the
  /// generator's year mode (the long-standing default); anything else is
  /// expressed as an end date. Any other length — from an edited plan or the
  /// end-date picker — sits between them.
  static const _lengthSteps = [30, 60, 90, 180, 365, 730];

  /// The plan's length in calendar days as the current configuration sets it.
  int get _lengthDays {
    if (_selectedType != PlanType.threeOldOneNew &&
        _goalMethod == _PlanGoalMethod.endDate) {
      final end = _endDate;
      if (end == null) return (_years > 0 ? _years : 1) * 365;
      final start = DateTime(_startDate.year, _startDate.month, _startDate.day);
      return DateTime(end.year, end.month, end.day).difference(start).inDays +
          1;
    }
    // Paced by a daily amount, or a fixed schedule: the length follows from
    // the generated plan.
    return _previewPlan()?.durationDays ?? 0;
  }

  /// Sets the plan's length, switching the pace back to length-based.
  void _setLength(int days) => setState(() => _applyLength(days));

  void _applyLength(int days) {
    _goalMethod = _PlanGoalMethod.endDate;
    if (days % 365 == 0) {
      _years = days ~/ 365;
      _endDate = null;
    } else {
      _years = 0;
      _endDate = DateTime(
        _startDate.year,
        _startDate.month,
        _startDate.day + days - 1,
      );
    }
  }

  /// Picks a reading method. Leaving "Choose books" goes back to the whole
  /// Bible paced by length.
  void _selectReading(PlanType type) {
    unawaited(widget.vibrationService.lightImpact());
    setState(() {
      _selectedType = type;
      if (type == PlanType.threeOldOneNew) {
        _years = 1;
      }
      if (_isCustomPlanExpanded) {
        _isCustomPlanExpanded = false;
        _selectedBooks
          ..clear()
          ..addAll(ReferenceParser.allBooks);
        _goalMethod = _PlanGoalMethod.endDate;
      }
    });
  }

  /// "Choose books": the sequential reading of the books picked in the book
  /// sheet, which opens straight away. Backing out of it changes nothing.
  Future<void> _selectChooseBooks() async {
    if (_isCustomPlanExpanded) return;
    unawaited(widget.vibrationService.lightImpact());
    final picked = await showBookPickerSheet(
      context,
      selected: const [],
      vibrationService: widget.vibrationService,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedType = PlanType.sequential;
      _isCustomPlanExpanded = true;
      _applyBooks(picked);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.web) return _buildWeb(context);
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = AppColors.of(context);
    final l10n = context.l10n;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SubHeader(
              title: _isEditing
                  ? l10n.createPlanEditTitle
                  : l10n.createPlanNewTitle,
              onBack: () => Navigator.pop(context),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.hPadding,
                  0,
                  AppSpacing.hPadding,
                  AppSpacing.gap16,
                ),
                children: [
                  // Who's reading — a field, not a fork (#809). Hidden while
                  // editing: an existing plan's audience never changes.
                  if (!_isEditing)
                    _section(
                      context,
                      l10n.createPlanSectionAudience,
                      _buildAudienceSection(context),
                      first: true,
                    ),
                  // One Name field for both audiences: a Shared plan has no
                  // title of its own, so for a group this names the Group.
                  _section(
                    context,
                    l10n.createPlanSectionName,
                    _buildNameField(context),
                    first: _isEditing,
                  ),
                  _section(context, l10n.createPlanSectionWhatToRead,
                      _buildReadingCard(context)),
                  _section(context, l10n.createPlanSectionPace,
                      _buildPaceCard(context)),
                  _section(context, l10n.createPlanSectionDayOne,
                      _buildDayOneCard(context)),
                  const SizedBox(height: AppSpacing.gap8),
                  _buildPreviewLine(context),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: colorScheme.surface,
          border: Border(top: BorderSide(color: appColors.border)),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.hPadding,
          AppSpacing.gap12,
          AppSpacing.hPadding,
          AppSpacing.gap12,
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            child: _buildSubmit(context),
          ),
        ),
      ),
    );
  }

  Widget _buildSubmit(BuildContext context) {
    final l10n = context.l10n;
    return AnimatedActionButton(
      key: const Key('create_plan_submit'),
      onPressed: _createPlan,
      isLoading: _isCreating,
      enableHapticFeedback: false,
      child: Text(_isEditing
          ? l10n.createPlanSaveChanges
          : _audience == PlanAudience.group
              ? l10n.createPlanStartGroupPlan
              : l10n.createPlanStartPlan),
    );
  }

  /// The website's page: the same fields as choices side by side, with the
  /// plan they make always beside them.
  Widget _buildWeb(BuildContext context) {
    final l10n = context.l10n;
    final columns = switch (Breakpoints.of(context)) {
      ScreenSize.phone => 1,
      ScreenSize.tablet => 2,
      ScreenSize.laptop => 3,
    };
    final isGroup = _audience == PlanAudience.group;

    Widget section(String title, Widget child) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: webSerif(context, 22)),
            ),
            const SizedBox(height: AppSpacing.gap12),
            child,
          ],
        );
    Widget choice(_Choice option) => WebChoiceCard(
          title: option.title,
          subtitle: option.subtitle,
          selected: option.selected,
          onTap: option.onTap,
        );

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: WebSubPage(
        controller: _scrollController,
        backLabel: l10n.journeyTitle,
        title: _isEditing ? l10n.createPlanEditTitle : l10n.createPlanNewTitle,
        child: WebColumns(
          sideWidth: 380,
          gap: 56,
          stickyTo: _scrollController,
          main: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 36,
            children: [
              if (!_isEditing)
                section(
                  l10n.createPlanSectionAudience,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      WebGrid(
                        columns: columns == 1 ? 1 : 2,
                        children: [
                          for (final option in _audienceOptions(context))
                            choice(option),
                        ],
                      ),
                      if (isGroup) ...[
                        const SizedBox(height: AppSpacing.gap12),
                        Text(
                          l10n.createPlanInviteNote,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ],
                  ),
                ),
              section(l10n.createPlanSectionName, _buildNameField(context)),
              section(
                l10n.createPlanSectionWhatToRead,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.gap12,
                  children: [
                    WebGrid(
                      columns: columns,
                      children: [
                        for (final option in _readingOptions(context))
                          choice(option),
                      ],
                    ),
                    if (_isCustomPlanExpanded)
                      _card(context, [
                        const SizedBox(height: AppSpacing.gap16),
                        _buildChosenBooks(context),
                      ]),
                  ],
                ),
              ),
              section(l10n.createPlanSectionPace, _buildPaceCard(context)),
              section(l10n.createPlanSectionDayOne, _buildWebDayOne(context)),
            ],
          ),
          side: _buildWebSummary(context),
        ),
      ),
    );
  }

  Widget _buildWebDayOne(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(AppSpacing.rField);
    final date = Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap16),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.gap12,
        children: [
          Flexible(
            child: Text(
              _startDateLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                color: _isEditing
                    ? theme.colorScheme.onSurfaceVariant
                    : theme.colorScheme.onSurface,
              ),
            ),
          ),
          if (!_isEditing) const Icon(Icons.calendar_today_outlined, size: 18),
        ],
      ),
    );
    return _card(context, [
      Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.cardPadding,
          vertical: AppSpacing.gap12,
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.gap12,
          runSpacing: AppSpacing.gap8,
          children: [
            Text(
              context.l10n.createPlanStartDate,
              style: theme.textTheme.titleMedium,
            ),
            if (_isEditing)
              date
            else
              Semantics(
                button: true,
                label: context.l10n.createPlanStartDate,
                child: Material(
                  type: MaterialType.transparency,
                  shape: RoundedRectangleBorder(
                    borderRadius: radius,
                    side: BorderSide(color: theme.colorScheme.outline),
                  ),
                  child: FocusRingInkWell(
                    key: const Key('create_plan_start_date'),
                    onTap: () => _selectDate(context, true),
                    borderRadius: radius,
                    child: date,
                  ),
                ),
              ),
          ],
        ),
      ),
    ]);
  }

  /// The plan as the form has it now: its name, where it lands, the first
  /// five days, and the button that starts it.
  Widget _buildWebSummary(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final plan = _previewPlan();
    final locale = planDateLocale(context);
    final dates = plan == null
        ? const <DateTime>[]
        : _scheduleDates(plan.schedule.length);

    return WebCard(
      padding: const EdgeInsets.all(AppSpacing.gap24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListenableBuilder(
            listenable: _titleController,
            builder: (context, _) {
              final name = _titleController.text.trim();
              return Text(
                name.isNotEmpty
                    ? name
                    : _audience == PlanAudience.group
                        ? l10n.webPlanYourGroup
                        : l10n.webPlanYours,
                style: webSerif(context, 26),
              );
            },
          ),
          const SizedBox(height: AppSpacing.gap4),
          Text(
            plan == null
                ? l10n.webPlanChooseBook
                : l10n.createPlanPreviewLine(
                    dates.length,
                    formatPlanDateShortWithYear(dates.last, locale),
                  ),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (plan != null) ...[
            const SizedBox(height: AppSpacing.gap12),
            WebDayRows(
              key: const Key('create_plan_first_days'),
              days: [
                for (final (i, day) in plan.schedule.take(5).indexed)
                  (
                    date: formatPlanDate(dates[i], locale),
                    passage: webPassage(context, day.readings),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('create_plan_preview'),
                style: const ButtonStyle(
                  padding: WidgetStatePropertyAll(EdgeInsets.zero),
                  minimumSize: WidgetStatePropertyAll(Size(44, 44)),
                ),
                onPressed: () => _showFullSchedule(context, plan),
                child: Text(l10n.webPlanShowMoreDays),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.gap12),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: _buildSubmit(context),
          ),
        ],
      ),
    );
  }

  /// A titled section of the form: serif section title, then its content.
  Widget _section(
    BuildContext context,
    String title,
    Widget child, {
    bool first = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(top: first ? AppSpacing.gap8 : AppSpacing.gap24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppTextStyles.sectionTitle(context)),
          const SizedBox(height: AppSpacing.gap12),
          child,
        ],
      ),
    );
  }

  /// A surface card holding rows separated by dividers.
  Widget _card(BuildContext context, List<Widget> children) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
        side: BorderSide(color: AppColors.of(context).border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  /// "Just you" / "With a group" as radio rows, matching "What to read".
  Widget _buildAudienceSection(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isGroup = _audience == PlanAudience.group;
    final l10n = context.l10n;

    return _card(context, [
      ..._optionRows(context, _audienceOptions(context)),
      if (isGroup)
        Container(
          margin: const EdgeInsets.fromLTRB(
            AppSpacing.cardPadding,
            0,
            AppSpacing.cardPadding,
            AppSpacing.gap12,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gap12,
            vertical: AppSpacing.gap8,
          ),
          decoration: BoxDecoration(
            color: colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(AppSpacing.rInset),
          ),
          child: Row(
            children: [
              Icon(
                Icons.link_rounded,
                size: AppSpacing.iconMd,
                color: colorScheme.onSecondaryContainer,
              ),
              const SizedBox(width: AppSpacing.gap8),
              Expanded(
                child: Text(
                  l10n.createPlanInviteNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
    ]);
  }

  void _selectAudience(PlanAudience value) {
    if (_audience == value) return;
    unawaited(widget.vibrationService.lightImpact());
    setState(() => _audience = value);
  }

  /// The plan's name, or for a group the Group's name.
  Widget _buildNameField(BuildContext context) {
    final isGroup = _audience == PlanAudience.group;
    return TextField(
      key: const Key('create_plan_title'),
      controller: _titleController,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(
        hintText: isGroup
            ? context.l10n.createPlanGroupNameHint
            : context.l10n.createPlanTitleHint,
        contentPadding: Breakpoints.web
            ? const EdgeInsets.symmetric(
                horizontal: AppSpacing.gap16,
                vertical: 18,
              )
            : null,
        helperText: isGroup ? context.l10n.createPlanGroupNameHelper : null,
      ),
    );
  }

  List<_Choice> _audienceOptions(BuildContext context) {
    final l10n = context.l10n;
    return [
      (
        title: l10n.createPlanJustYou,
        subtitle: l10n.createPlanJustYouSubtitle,
        selected: _audience == PlanAudience.solo,
        onTap: () => _selectAudience(PlanAudience.solo),
      ),
      (
        title: l10n.createPlanWithGroup,
        subtitle: l10n.createPlanWithGroupSubtitle,
        selected: _audience == PlanAudience.group,
        onTap: () => _selectAudience(PlanAudience.group),
      ),
    ];
  }

  /// The reading methods.
  List<_Choice> _readingOptions(BuildContext context) {
    final l10n = context.l10n;
    _Choice method(PlanType type, String title, String subtitle) => (
          title: title,
          subtitle: subtitle,
          selected: !_isCustomPlanExpanded && _selectedType == type,
          onTap: () => _selectReading(type),
        );
    return [
      method(PlanType.sequential, l10n.createPlanInOrder,
          l10n.createPlanInOrderSubtitle),
      method(PlanType.portions, l10n.createPlanBalanced,
          l10n.createPlanBalancedSubtitle),
      method(PlanType.threeOldOneNew, l10n.createPlanThreeOneNew,
          l10n.createPlanThreeOneNewSubtitle),
      method(PlanType.otOnly, l10n.createPlanOldTestament,
          l10n.createPlanOldTestamentSubtitle),
      method(PlanType.ntOnly, l10n.createPlanNewTestament,
          l10n.createPlanNewTestamentSubtitle),
      (
        title: l10n.createPlanChooseBooks,
        subtitle: l10n.createPlanChooseBooksSubtitle,
        selected: _isCustomPlanExpanded,
        onTap: _selectChooseBooks,
      ),
    ];
  }

  /// The reading methods as one list of radio rows.
  Widget _buildReadingCard(BuildContext context) => _card(context, [
        ..._optionRows(context, _readingOptions(context)),
        if (_isCustomPlanExpanded) _buildChosenBooks(context),
      ]);

  List<Widget> _optionRows(BuildContext context, List<_Choice> options) => [
        for (final (i, option) in options.indexed) ...[
          if (i > 0) const Divider(height: 1),
          _readingRow(
            context,
            title: option.title,
            subtitle: option.subtitle,
            selected: option.selected,
            onTap: option.onTap,
          ),
        ],
      ];

  Widget _readingRow(
    BuildContext context, {
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Semantics(
      checked: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      label: '$title, $subtitle',
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.cardPadding,
            vertical: AppSpacing.gap12,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.gap2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.gap12),
              _radio(context, selected, size: AppSpacing.iconMd),
            ],
          ),
        ),
      ),
    );
  }

  Widget _radio(BuildContext context, bool selected, {required double size}) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? colorScheme.primary : colorScheme.outline,
          width: selected ? size * 0.3 : 1.5,
        ),
      ),
    );
  }

  /// What "Choose books" reads: a summary, a chip per book, and the way back
  /// into the book sheet.
  Widget _buildChosenBooks(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final books = _plannedChapters();
    final total = books.fold<int>(
      0,
      (acc, book) => acc + (ReferenceParser.chapterCount(book) ?? 0),
    );
    final scheduled = total;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.cardPadding,
        0,
        AppSpacing.cardPadding,
        AppSpacing.gap12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.createPlanBooksSummary(
              context.l10n.createPlanBookCount(books.length),
              context.l10n.createPlanChaptersScheduled(scheduled),
            ),
            key: const Key('create_plan_books_summary'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.gap8),
          Wrap(
            spacing: AppSpacing.gap6,
            runSpacing: AppSpacing.gap6,
            children: [
              for (final book in books)
                Container(
                  key: Key('create_plan_book_chip_$book'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.gap12,
                    vertical: AppSpacing.gap6,
                  ),
                  decoration: BoxDecoration(
                    color: appColors.primarySoft,
                    borderRadius: BorderRadius.circular(AppSpacing.rChip),
                    border: Border.all(
                      color: appColors.primaryLine,
                    ),
                  ),
                  child: Text(
                    context.bibleRef(book),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: appColors.primaryPress,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.gap4),
          TextButton(
            key: const Key('create_plan_change_books'),
            onPressed: _changeBooks,
            style: AppButtonStyles.compactText(context).copyWith(
              minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.gap8),
              child: Text(context.l10n.createPlanChangeBooks),
            ),
          ),
        ],
      ),
    );
  }

  /// The daily-amount pace "Choose books" offers on top of Length.
  Widget _buildPaceBy(BuildContext context) {
    final theme = Theme.of(context);
    final perDay = _customChaptersPerDay ?? 1;
    final l10n = context.l10n;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.cardPadding,
        AppSpacing.gap12,
        AppSpacing.cardPadding,
        AppSpacing.gap4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.createPlanPaceBy, style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.gap4),
          _buildGoalOption(_PlanGoalMethod.endDate, l10n.createPlanLength),
          _buildGoalOption(
            _PlanGoalMethod.chaptersPerDay,
            l10n.createPlanChaptersADay,
            stepper: _RoundStepper(
              value: '$perDay',
              decrementLabel: l10n.createPlanOneChapterFewer,
              incrementLabel: l10n.createPlanOneChapterMore,
              decrementKey: const Key('create_plan_chapters_dec'),
              incrementKey: const Key('create_plan_chapters_inc'),
              onDecrement: perDay > 1
                  ? () => setState(() => _customChaptersPerDay = perDay - 1)
                  : null,
              onIncrement: perDay < _maxChaptersPerDay
                  ? () => setState(() => _customChaptersPerDay = perDay + 1)
                  : null,
              vibrationService: widget.vibrationService,
            ),
          ),
        ],
      ),
    );
  }

  static const _maxChaptersPerDay = 20;

  Widget _buildGoalOption(
    _PlanGoalMethod method,
    String label, {
    String? subtitle,
    Widget? stepper,
  }) {
    final isSelected = _goalMethod == method;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Semantics(
      checked: isSelected,
      inMutuallyExclusiveGroup: true,
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.rChip),
        onTap: () {
          unawaited(widget.vibrationService.lightImpact());
          setState(() {
            _goalMethod = method;
            // A daily amount starts from a sensible value instead of empty.
            if (method == _PlanGoalMethod.chaptersPerDay) {
              _customChaptersPerDay ??= 3;
            }
          });
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              _radio(context, isSelected, size: 18),
              const SizedBox(width: AppSpacing.gap12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: isSelected
                            ? colorScheme.onSurface
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: AppSpacing.gap2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (isSelected && stepper != null) stepper,
            ],
          ),
        ),
      ),
    );
  }

  /// Length stepper and reading-day chips.
  Widget _buildPaceCard(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final fixed = _selectedType == PlanType.threeOldOneNew;
    final length = _lengthDays;
    final l10n = context.l10n;
    final shorter = _lengthSteps.lastWhere(
      (days) => days < length,
      orElse: () => 0,
    );
    final longer = _lengthSteps.firstWhere(
      (days) => days > length,
      orElse: () => 0,
    );

    final lengthLabel =
        Text(l10n.createPlanLength, style: theme.textTheme.titleMedium);
    final stepper = _RoundStepper(
      value: l10n.createPlanLengthDays(length),
      decrementLabel: l10n.createPlanShorter,
      incrementLabel: l10n.createPlanLonger,
      decrementKey: const Key('create_plan_length_dec'),
      incrementKey: const Key('create_plan_length_inc'),
      valueKey: const Key('create_plan_length'),
      onDecrement: fixed || shorter == 0 ? null : () => _setLength(shorter),
      onIncrement: fixed || longer == 0 ? null : () => _setLength(longer),
      // Any other length: pick the end date directly.
      onTapValue: fixed
          ? null
          : () async {
              final before = _endDate;
              await _selectDate(context, false);
              if (mounted && _endDate != before) {
                setState(() => _goalMethod = _PlanGoalMethod.endDate);
              }
            },
      vibrationService: widget.vibrationService,
    );

    return _card(context, [
      if (_isCustomPlanExpanded) ...[
        _buildPaceBy(context),
        const Divider(height: 1),
      ],
      // A daily amount sets the pace itself, so the Length row only belongs
      // to the length-paced plans.
      if (!_isCustomPlanExpanded || _goalMethod == _PlanGoalMethod.endDate) ...[
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.cardPadding,
            vertical: AppSpacing.gap12,
          ),
          // The stepper drops below the label when the text is large.
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.gap12,
            runSpacing: AppSpacing.gap12,
            children: [lengthLabel, stepper],
          ),
        ),
        const Divider(height: 1),
      ],
      Padding(
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: fixed
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    size: AppSpacing.iconSm,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.gap8),
                  Expanded(
                    child: Text(
                      l10n.createPlanFixedScheduleNote,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.createPlanReadingDays,
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.gap12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: Breakpoints.web ? 380 : double.infinity,
                      ),
                      child: _buildDayChips(context),
                    ),
                  ),
                ],
              ),
      ),
    ]);
  }

  String _fullDayName(int day) {
    final l10n = context.l10n;
    return switch (day) {
      7 => l10n.createPlanDaySunday,
      1 => l10n.createPlanDayMonday,
      2 => l10n.createPlanDayTuesday,
      3 => l10n.createPlanDayWednesday,
      4 => l10n.createPlanDayThursday,
      5 => l10n.createPlanDayFriday,
      6 => l10n.createPlanDaySaturday,
      _ => '',
    };
  }

  /// The seven weekday selectors. On narrow screens they wrap into balanced
  /// rows so every chip keeps a target of at least 48x48dp.
  Widget _buildDayChips(BuildContext context) {
    final l10n = context.l10n;
    final days = [
      (7, l10n.createPlanDayLetterSun),
      (1, l10n.createPlanDayLetterMon),
      (2, l10n.createPlanDayLetterTue),
      (3, l10n.createPlanDayLetterWed),
      (4, l10n.createPlanDayLetterThu),
      (5, l10n.createPlanDayLetterFri),
      (6, l10n.createPlanDayLetterSat),
    ];

    if (Breakpoints.web) {
      return Row(
        children: [
          for (final (day, label) in days)
            Expanded(child: _dayChip(day, label)),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const minTarget = 48.0;
        final perRow =
            (constraints.maxWidth / minTarget).floor().clamp(1, days.length);
        final rowCount = (days.length / perRow).ceil();
        final columns = (days.length / rowCount).ceil();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var start = 0; start < days.length; start += columns)
              Row(
                children: [
                  for (final (day, label) in days.skip(start).take(columns))
                    Expanded(child: _dayChip(day, label)),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _dayChip(int day, String label) {
    final isSelected = _readingDays.contains(day);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (Breakpoints.web) {
      final radius = BorderRadius.circular(AppSpacing.rPill);
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap2),
        child: Semantics(
          checked: isSelected,
          button: true,
          label: _fullDayName(day),
          excludeSemantics: true,
          onTap: () => _toggleDay(day),
          child: Material(
            color: isSelected
                ? colorScheme.primary
                : colorScheme.surfaceContainerLowest,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: isSelected
                  ? BorderSide.none
                  : BorderSide(color: AppColors.of(context).borderStrong),
            ),
            child: FocusRingInkWell(
              key: Key('create_plan_day_$day'),
              onTap: () => _toggleDay(day),
              borderRadius: radius,
              child: SizedBox(
                height: 48,
                child: Center(
                  child: Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: isSelected
                          ? colorScheme.onPrimary
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      checked: isSelected,
      button: true,
      label: _fullDayName(day),
      child: GestureDetector(
        key: Key('create_plan_day_$day'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          unawaited(widget.vibrationService.lightImpact());
          _toggleDay(day);
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: AppSpacing.gap40,
              height: AppSpacing.gap40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected
                    ? colorScheme.primary
                    : colorScheme.surfaceContainerLow,
                border: isSelected
                    ? null
                    : Border.all(color: AppColors.of(context).border),
              ),
              child: Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: isSelected
                      ? colorScheme.onPrimary
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Start date and a look at the first few days. The date is fixed while
  /// editing: the schedule is anchored to the plan's existing progress, so it
  /// must not drift out from under recorded readings.
  Widget _buildDayOneCard(BuildContext context) {
    final plan = _previewPlan();

    return _card(context, [
      _valueRow(
        context,
        key: const Key('create_plan_start_date'),
        label: context.l10n.createPlanStartDate,
        value: _startDateLabel,
        onTap: _isEditing ? null : () => _selectDate(context, true),
      ),
      if (plan != null) _buildFirstDays(context, plan),
    ]);
  }

  /// The first three days the reader will read, inset in the Day one card.
  Widget _buildFirstDays(BuildContext context, ReadingPlan plan) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final days = plan.schedule.take(3).toList();
    final dates = _scheduleDates(days.length, from: _startDate);

    return Container(
      key: const Key('create_plan_first_days'),
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.cardPadding,
        0,
        AppSpacing.cardPadding,
        AppSpacing.cardPadding,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gap12,
        vertical: AppSpacing.gap4,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.rInset),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < days.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.gap8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: context.l10n.createPlanDayLabel(days[i].day),
                          style: AppTextStyles.eyebrow(context).copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        TextSpan(
                            text: ' · '
                                '${formatPlanDate(dates[i], planDateLocale(context))}'),
                      ],
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.gap2),
                  Text(
                    formatChapterRun(days[i].readings,
                        bookName: context.bibleRef),
                    style: theme.textTheme.titleLarge,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _valueRow(
    BuildContext context, {
    required Key key,
    required String label,
    required String value,
    required VoidCallback? onTap,
    String? subtitle,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final enabled = onTap != null;

    return InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.cardPadding,
          vertical: AppSpacing.gap16,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: theme.textTheme.titleMedium),
                  if (subtitle != null) ...[
                    const SizedBox(height: AppSpacing.gap2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Text(
              value,
              style: theme.textTheme.labelLarge?.copyWith(
                color: enabled
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
            ),
            if (enabled) ...[
              const SizedBox(width: AppSpacing.gap4),
              Icon(
                Icons.chevron_right,
                size: AppSpacing.iconMd,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// One line saying where the current configuration lands; tapping it opens
  /// the full schedule.
  Widget _buildPreviewLine(BuildContext context) {
    final plan = _previewPlan();
    if (plan == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final days = plan.schedule.length;
    final dates = _scheduleDates(days, from: _startDate);

    return Semantics(
      button: true,
      hint: context.l10n.createPlanViewFullSchedule,
      child: InkWell(
        key: const Key('create_plan_preview'),
        borderRadius: BorderRadius.circular(AppSpacing.rChip),
        onTap: () => _showFullSchedule(context, plan),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gap4,
              vertical: AppSpacing.gap12,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    context.l10n
                        .createPlanPreviewLine(days, _formatDate(dates.last)),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.gap4),
                Icon(
                  Icons.chevron_right,
                  size: AppSpacing.iconMd,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A minus / value / plus control with round 40px buttons and a serif value,
/// used for the plan's length and its daily amount. A null callback dims and
/// disables that button.
class _RoundStepper extends StatelessWidget {
  final String value;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;
  final VoidCallback? onTapValue;
  final String decrementLabel;
  final String incrementLabel;
  final Key? decrementKey;
  final Key? incrementKey;
  final Key? valueKey;
  final VibrationService vibrationService;

  const _RoundStepper({
    required this.value,
    required this.onDecrement,
    required this.onIncrement,
    required this.decrementLabel,
    required this.incrementLabel,
    required this.vibrationService,
    this.onTapValue,
    this.decrementKey,
    this.incrementKey,
    this.valueKey,
  });

  @override
  Widget build(BuildContext context) {
    final valueText = Text(
      value,
      key: valueKey,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleLarge,
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button(
            context, decrementKey, Icons.remove, decrementLabel, onDecrement),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 84),
            child: onTapValue == null
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.gap8,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: valueText,
                    ),
                  )
                : ConstrainedBox(
                    constraints:
                        const BoxConstraints(minWidth: 84, minHeight: 48),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppSpacing.rChip),
                      onTap: onTapValue,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.gap8,
                        ),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: valueText,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        _button(context, incrementKey, Icons.add, incrementLabel, onIncrement),
      ],
    );
  }

  Widget _button(
    BuildContext context,
    Key? key,
    IconData icon,
    String label,
    VoidCallback? onTap,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Material(
          key: key,
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled
                ? () {
                    unawaited(vibrationService.lightImpact());
                    onTap();
                  }
                : null,
            child: Center(
              child: Container(
                width: Breakpoints.web ? 44 : AppSpacing.gap40,
                height: Breakpoints.web ? 44 : AppSpacing.gap40,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.of(context).border),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: AppSpacing.iconSm,
                  color: enabled
                      ? colorScheme.primary
                      : colorScheme.outline.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
