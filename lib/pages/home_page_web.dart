part of 'home_page.dart';

/// Today on the website. The same readings, marks and links as in the apps,
/// laid out in columns.
extension _HomePageWeb on HomePageState {
  Widget _buildWeb(BuildContext context) {
    final now = widget.dateProvider();
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => _loadInitialData(forceRefresh: true),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: PageWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppHeader(
                    auth: widget.auth,
                    firestore: widget.firestore,
                    vibrationService: widget.vibrationService,
                    dateProvider: widget.dateProvider,
                    eyebrow: _dateEyebrow(now),
                    title: _greeting(now),
                    padded: false,
                    status: CheckInCalendarButton(
                      date: now,
                      done: _readToday,
                      onPressed: openCheckInPage,
                    ),
                    syncIndicator: AmbientSyncIndicator(
                      connectivityService: widget.connectivityService,
                      hasPendingWrites: _isSyncing,
                    ),
                  ),
                  SkeletonLoader(
                    loading: _initialLoading,
                    skeleton: const TodayGridSkeleton(),
                    child: _buildWebContent(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Whether a page over the tabs, such as an invite, was opened first. On the
  /// web the check-in doesn't open over it.
  bool get _webPageOnTop =>
      Breakpoints.web &&
      !(ModalRoute.of(Navigator.of(context).context)?.isCurrent ?? true);

  Widget _buildWebCheckIn() {
    final uid = widget.auth.currentUser?.uid;
    return TearCheckInPage(
      date: widget.dateProvider(),
      readToday: _readToday,
      totalDays: _totalReadDays,
      readDates: Set.of(_readDates),
      otherReaders: _webReaders.where((m) => m.uid != uid).length,
      onSetRead: (read) async {
        if (_readToday != read) await _toggleReadStatus(showSnackBar: false);
        return _readToday == read;
      },
      onClose: () => Navigator.of(context, rootNavigator: true).pop(),
    );
  }

  Widget _buildWebContent(BuildContext context) {
    if (widget.auth.currentUser == null) {
      return Text(context.l10n.homeUserNotSignedIn);
    }
    final items = _buildReadingItems();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final card in _buildCallerCards(context))
          if (card is CallerTodayCard)
            Padding(
              padding: EdgeInsets.only(
                bottom: Breakpoints.isLaptop(context) ? 28 : AppSpacing.gap20,
              ),
              child: card,
            ),
        if (items.isEmpty)
          _buildWebNew(context)
        else
          _buildWebReadings(context, items),
      ],
    );
  }

  Widget _buildWebReadings(
    BuildContext context,
    List<ActiveReadingItem> items,
  ) {
    final l10n = context.l10n;
    final primary = items.first;
    final ended = primary.state == PlanLifecycle.wrapup;
    final behind = primary.status.behindCount;

    return TodayGrid(
      hero: TodaySection(
        title: l10n.homeTodaysReading,
        actionLabel: l10n.homeSchedule,
        onAction: () => _openPrimarySchedule(primary),
        child: ended
            ? _buildWebEndedHero(context, primary)
            : _webRestDay(primary)
                ? _buildWebRestHero(context, primary)
                : _buildWebReadingHero(context, primary),
      ),
      side: ended
          ? _buildWebReadingsLeft(context, primary)
          : _buildWebWeek(context, primary),
      rows: [
        if (ended)
          TodayRow(
            icon: (color) => Icon(Icons.add_rounded, size: 20, color: color),
            title: l10n.webTodayNextPlan,
            subtitle: l10n.webTodayNextPlanSubtitle,
            onTap: _openWebNewPlan,
          )
        else if (behind > 0)
          TodayRow(
            icon: (color) => Icon(Icons.eco_outlined, size: 20, color: color),
            title: l10n.catchUpReadingsBehind(behind),
            subtitle: l10n.webTodayBehindSubtitle,
            onTap: () => _openPrimarySchedule(primary),
            highlighted: true,
          ),
        for (final item in items.skip(1))
          TodayRow(
            icon: (color) => Icon(
              item.isGroup
                  ? Icons.people_outline_rounded
                  : Icons.explore_outlined,
              size: 20,
              color: color,
            ),
            title: item.isGroup ? l10n.homeTogether(item.title) : item.title,
            subtitle: _webRowStatus(context, item),
            onTap: () => _openPrimarySchedule(item),
          ),
      ],
      last: _buildWebCircle(context),
    );
  }

  /// Whether there is nothing to mark for [item] today: no reading is due, or
  /// the last one due is from an earlier day and already read.
  bool _webRestDay(ActiveReadingItem item) {
    if (item.isGroup) return item.todaySchedule == null;
    final entry = item.status.currentEntry;
    return entry == null ||
        (entry.completed &&
            DateUtils.dateOnly(entry.date)
                .isBefore(DateUtils.dateOnly(widget.dateProvider())));
  }

  String _webHeroLabel(BuildContext context, ActiveReadingItem item) =>
      item.isGroup ? context.l10n.homeTogether(item.title) : item.title;

  IconData _webHeroIcon(ActiveReadingItem item) =>
      item.isGroup ? Icons.people_outline_rounded : Icons.explore_outlined;

  String? _webHeroCount(BuildContext context, ActiveReadingItem item) =>
      item.status.total == 0
          ? null
          : context.l10n
              .homeDoneOfTotalRead(item.status.doneCount, item.status.total);

  Widget _buildWebReadingHero(BuildContext context, ActiveReadingItem item) {
    final l10n = context.l10n;
    final group = item is ActiveGroupReading ? item : null;
    final entry = item.status.currentEntry;
    final read =
        group != null ? _groupReadToday(group) : entry?.completed ?? false;
    final busy = group != null
        ? _groupMarkingIds.contains(group.group.id)
        : _planToggleLoading;
    void toggle() => group != null
        ? _toggleGroupReading(group)
        : _togglePlanReadingFor(item.plan!, item.progress!, entry!.index);

    return TodayHero(
      icon: _webHeroIcon(item),
      label: _webHeroLabel(context, item),
      trailing: _webHeroCount(context, item),
      headline: _formatReadings(
        group?.todaySchedule?.chapters ?? item.status.currentReadings,
        bookName: context.bibleRef,
      ),
      actions: [
        if (read)
          _buildWebReadRow(
            context,
            onUndo: busy
                ? null
                // While the toast is up its own Undo also takes back the
                // showing up that came with the mark.
                : () => _burstUndo.count > 0 ? _burstUndo.undoAll() : toggle(),
          )
        else
          WebButton(
            label: group != null
                ? l10n.homeReadWithYourGroupAction
                : l10n.homeMarkAsRead,
            icon: Icons.check_rounded,
            onPressed: busy ? null : toggle,
            height: 52,
            minWidth: 280,
          ),
      ],
      footer: !_autoMarkPlanRead
          ? null
          // Kept once read, so the card doesn't change height.
          : Padding(
              padding: const EdgeInsets.only(top: AppSpacing.gap12),
              child: read
                  ? const SizedBox(height: 20)
                  : _buildWebCountsHint(context),
            ),
    );
  }

  Widget _buildWebReadRow(
    BuildContext context, {
    required VoidCallback? onUndo,
  }) {
    final l10n = context.l10n;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TodayCheck(size: 28),
          const SizedBox(width: AppSpacing.gap12),
          Flexible(
            child: Text(
              _readToday ? l10n.webTodayShownUp : l10n.webTodayRead,
              style: webText(context, 15, weight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: onUndo,
            style: AppButtonStyles.sectionLink(context, 44).copyWith(
              visualDensity: VisualDensity.standard,
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: AppSpacing.gap12),
              ),
              textStyle: WidgetStatePropertyAll(
                webText(context, 14, weight: FontWeight.w600),
              ),
              // Also while it is off for the moment the mark is being saved.
              foregroundColor: WidgetStatePropertyAll(
                Theme.of(context).colorScheme.primary,
              ),
            ),
            child: Text(l10n.burstUndoUndo),
          ),
        ],
      ),
    );
  }

  Widget _buildWebCountsHint(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 20),
      child: Row(
        children: [
          Icon(Icons.wb_sunny_outlined, size: AppSpacing.iconSm, color: color),
          const SizedBox(width: AppSpacing.gap6),
          Flexible(
            child: Text(
              context.l10n.homeAlsoCountsAsShowingUp,
              style: webText(context, 13, color: color, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  /// The first reading of [item] after today, with its day in words.
  (String, DateTime)? _webNext(BuildContext context, ActiveReadingItem item) {
    final today = DateUtils.dateOnly(widget.dateProvider());
    for (final entry in item.status.entries) {
      final date = DateUtils.dateOnly(entry.date);
      if (date.isAfter(today) && !entry.completed) {
        return (
          _formatReadings(entry.readings, bookName: context.bibleRef),
          date,
        );
      }
    }
    return null;
  }

  bool _webIsTomorrow(DateTime date) {
    final now = widget.dateProvider();
    return DateUtils.isSameDay(
      date,
      DateTime(now.year, now.month, now.day + 1),
    );
  }

  /// `Wed, Nov 4`
  String _webDate(BuildContext context, DateTime date) =>
      DateFormat.MMMEd(Localizations.maybeLocaleOf(context)?.toString())
          .format(date);

  Widget _buildWebRestHero(BuildContext context, ActiveReadingItem item) {
    final l10n = context.l10n;
    final next = _webNext(context, item);
    return TodayHero(
      icon: _webHeroIcon(item),
      label: _webHeroLabel(context, item),
      trailing: _webHeroCount(context, item),
      headline: l10n.homeRestDay,
      body: next == null
          ? l10n.webTodayRestDay
          : _webIsTomorrow(next.$2)
              ? l10n.webTodayRestNextTomorrow(next.$1)
              : l10n.webTodayRestNextOn(next.$1, _webDate(context, next.$2)),
      actions: [
        if (!_readToday)
          WebButton(label: l10n.webTodayShowUp, onPressed: openCheckInPage),
        WebButton(
          label: l10n.homeViewSchedule,
          onPressed: () => _openPrimarySchedule(item),
          primary: false,
        ),
      ],
    );
  }

  Widget _buildWebEndedHero(BuildContext context, ActiveReadingItem item) {
    final l10n = context.l10n;
    final status = item.status;
    final group = item.group;
    return TodayHero(
      icon: _webHeroIcon(item),
      label: _webHeroLabel(context, item),
      trailing: _webHeroCount(context, item),
      headline: l10n.webTodayFinishAtYourPace,
      body: l10n.webTodayEndedBody(
        status.remaining,
        status.total,
        DateFormat.MMMMd(Localizations.maybeLocaleOf(context)?.toString())
            .format(status.lastDate!),
      ),
      actions: [
        WebButton(
          label: l10n.homeKeepReading,
          onPressed: () => _openPrimarySchedule(item),
        ),
        if (group == null || group.ownerUid == widget.auth.currentUser?.uid)
          WebButton(
            label: l10n.homeAdjustPace,
            onPressed: () => _adjustPace(item),
            primary: false,
          ),
      ],
    );
  }

  /// The first readings still unread; the schedule has the rest.
  Widget _buildWebReadingsLeft(BuildContext context, ActiveReadingItem item) =>
      TodaySection(
        title: context.l10n.webTodayReadingsLeft,
        child: TodayList(
          children: [
            for (final entry
                in item.status.entries.where((e) => !e.completed).take(4))
              TodayListRow(
                title:
                    _formatReadings(entry.readings, bookName: context.bibleRef),
                detail: context.l10n
                    .webTodayFromDate(_webDate(context, entry.date)),
              ),
          ],
        ),
      );

  /// Monday to Sunday of the week of today.
  Widget _buildWebWeek(BuildContext context, ActiveReadingItem item) {
    final locale = Localizations.maybeLocaleOf(context)?.toString();
    final today = DateUtils.dateOnly(widget.dateProvider());
    final monday =
        DateTime(today.year, today.month, today.day - today.weekday + 1);
    final nextMonday = DateTime(monday.year, monday.month, monday.day + 7);
    final week = item.status.entries.where((entry) {
      final date = DateUtils.dateOnly(entry.date);
      return !date.isBefore(monday) && date.isBefore(nextMonday);
    });
    final group = item is ActiveGroupReading ? item : null;

    return TodaySection(
      title: context.l10n.webTodayThisWeek,
      child: TodayList(
        children: [
          for (final entry in week)
            TodayWeekRow(
              day: toBeginningOfSentenceCase(
                DateFormat.E(locale).format(entry.date),
              ),
              reading:
                  _formatReadings(entry.readings, bookName: context.bibleRef),
              today: DateUtils.isSameDay(entry.date, today),
              done: group != null && DateUtils.isSameDay(entry.date, today)
                  ? _groupReadToday(group)
                  : entry.completed,
            ),
          if (week.isEmpty)
            SizedBox(
              height: 72,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  context.l10n.webTodayNothingThisWeek,
                  style: webText(
                    context,
                    15,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _webRowStatus(BuildContext context, ActiveReadingItem item) {
    if (item.state != PlanLifecycle.wrapup && _webRestDay(item)) {
      if (_webNext(context, item) case (final reading, final date)) {
        return _webIsTomorrow(date)
            ? context.l10n.webTodayNextTomorrow(reading)
            : context.l10n.webTodayNextOn(reading, _webDate(context, date));
      }
    }
    return _miniStatusText(context, item);
  }

  /// Everyone in the reader's groups who has read today, the reader first.
  List<GroupMemberProgressData> get _webReaders {
    final uid = widget.auth.currentUser?.uid;
    final readers = <String, GroupMemberProgressData>{
      for (final group in _readingsSnapshot.groupReadings)
        for (final member in group.members)
          if (member.uid == uid ? _readToday : member.completion >= 1)
            member.uid: member,
    };
    return [
      ...readers.values.where((m) => m.uid == uid),
      ...readers.values.where((m) => m.uid != uid),
    ];
  }

  /// Null on a day none of the groups reads: who has read is only known for a
  /// group's reading of the day.
  Widget? _buildWebCircle(BuildContext context) {
    if (_readingsSnapshot.groupReadings.every((g) => g.todaySchedule == null)) {
      return null;
    }
    final l10n = context.l10n;
    final uid = widget.auth.currentUser?.uid;
    final readers = _webReaders;
    final names = [
      for (final reader in readers.take(2))
        reader.uid == uid
            ? l10n.webTodayYou
            : reader.name.trim().split(' ').first,
    ];
    return TodayRow(
      icon: (color) => CircleGlyph(color: color, size: 20),
      title: l10n.webTodayReaders(readers.length),
      subtitle: switch (readers.length) {
        0 => l10n.homePresenceBeFirst,
        1 => names.first,
        2 => l10n.webTodayTwoReaders(names.first, names.last),
        final count => l10n.webTodayReadersMore(names.join(', '), count - 2),
      },
      trailing: readers.isEmpty
          ? null
          // The reader is named in the text; the faces are the others'.
          : TodayReaders(
              members: readers.length == 1
                  ? readers
                  : readers.where((m) => m.uid != uid).toList(),
            ),
      onTap: () => widget.onOpenCommunity?.call(),
    );
  }

  /// Today before the first plan.
  Widget _buildWebNew(BuildContext context) {
    final l10n = context.l10n;
    final guest = widget.auth.currentUser?.isAnonymous ?? false;
    return TodayGrid(
      allOnPhone: true,
      hero: TodaySection(
        title: l10n.webTodayYourReading,
        child: TodayHero(
          icon: Icons.explore_outlined,
          label: l10n.webTodayFirstPlan,
          headline: l10n.homeStartReadingPlan,
          body: l10n.webTodayFirstPlanBody,
          actions: [
            WebButton(
              label: l10n.webTodayChooseReading,
              onPressed: _openWebNewPlan,
            ),
          ],
        ),
      ),
      side: TodaySection(
        title: l10n.webTodayGoodPlaces,
        child: TodayList(
          children: [
            TodayListRow(
              title: l10n.webTodayWholeBible,
              detail: l10n.webTodayWholeBibleSubtitle,
              onTap: _openWebNewPlan,
            ),
            TodayListRow(
              title: l10n.createPlanNewTestament,
              detail: l10n.webTodayNewTestamentSubtitle,
              onTap: () => _openWebNewPlan(type: PlanType.ntOnly, days: 90),
            ),
            TodayListRow(
              title: l10n.webTodayGospels,
              detail: l10n.webTodayGospelsSubtitle,
              onTap: () => _openWebNewPlan(
                books: const ['Matthew', 'Mark', 'Luke', 'John'],
                days: 30,
              ),
            ),
            TodayListRow(
              title: context.bibleRef('Psalms'),
              detail: l10n.webTodayPsalmsSubtitle,
              onTap: () => _openWebNewPlan(books: const ['Psalms'], days: 60),
            ),
          ],
        ),
      ),
      rows: [
        if (!_readToday)
          TodayRow(
            icon: (color) => TodayGlyph(color: color, size: 20),
            title: l10n.webTodayShowUp,
            subtitle: l10n.webTodayShowUpSubtitle,
            onTap: openCheckInPage,
          ),
        // Groups need an account; for a guest Circle's tab asks for one.
        TodayRow(
          icon: (color) =>
              Icon(Icons.people_outline_rounded, size: 20, color: color),
          title: l10n.communityFindGroup,
          subtitle: l10n.webTodayFindGroupSubtitle,
          onTap: () => guest
              ? widget.onOpenCommunity?.call()
              : EmptyGroupState.openFindGroup(
                  context,
                  groupService: widget.groupService,
                  auth: widget.auth,
                  vibrationService: widget.vibrationService,
                ),
        ),
      ],
      last: TodayRow(
        icon: (color) => CircleGlyph(color: color, size: 20),
        title: l10n.communityHaveCode,
        subtitle: l10n.webTodayHaveCodeSubtitle,
        onTap: () => guest
            ? widget.onOpenCommunity?.call()
            : EmptyGroupState.openHaveCode(
                context,
                groupService: widget.groupService,
                auth: widget.auth,
                vibrationService: widget.vibrationService,
              ),
      ),
    );
  }

  void _openWebNewPlan({
    PlanType type = PlanType.sequential,
    List<String>? books,
    int? days,
  }) {
    unawaited(widget.vibrationService.lightImpact());
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreatePlanPage(
          firestore: widget.firestore,
          auth: widget.auth,
          vibrationService: widget.vibrationService,
          groupService: widget.groupService,
          initialType: type,
          initialBooks: books,
          initialLengthDays: days,
        ),
      ),
    );
  }
}
