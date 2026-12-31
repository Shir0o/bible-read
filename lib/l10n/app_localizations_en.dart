// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Bible Reading Challenge';

  @override
  String planDayListDayLabel(int day) {
    return 'DAY $day';
  }

  @override
  String get planDayListSetTag => 'SET';

  @override
  String planDayListFewerOnDay(int day) {
    return 'One chapter fewer on day $day';
  }

  @override
  String planDayListMoreOnDay(int day) {
    return 'One chapter more on day $day';
  }

  @override
  String get scheduleItemTileEdit => 'Edit';

  @override
  String get scheduleItemTileDelete => 'Delete';

  @override
  String get rebuildConfirmTitle => 'Reschedule for everyone?';

  @override
  String rebuildConfirmLeadInFinishing(String start, int days, String finish) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days reading days',
      one: '1 reading day',
    );
    return 'The plan picks up at $start, with $_temp0 left, finishing $finish.';
  }

  @override
  String get rebuildConfirmEveryone =>
      'This changes the dates for everyone in the group.';

  @override
  String get rebuildConfirmMarksKept => 'Chapters already read stay marked.';

  @override
  String rebuildConfirmMarksKeptLike(String example) {
    return 'Chapters already read stay marked, like $example.';
  }

  @override
  String get rebuildConfirmCancel => 'Cancel';

  @override
  String get rebuildConfirmAccept => 'Reschedule';

  @override
  String rebuildConfirmOneBookLeaving(int count, String book) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters of $book leave the plan.',
      one: '1 chapter of $book leaves the plan.',
    );
    return '$_temp0';
  }

  @override
  String rebuildConfirmBookChapters(int count, String book) {
    return '$count of $book';
  }

  @override
  String rebuildConfirmBooksLeaving(String items, String last) {
    return '$items and $last leave the plan.';
  }

  @override
  String get schedulePreviewOneReading => '1 reading';

  @override
  String schedulePreviewReadingCount(int count) {
    return '$count readings';
  }

  @override
  String schedulePreviewPerWeek(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '~$count readings/week',
      one: '~1 reading/week',
    );
    return '$_temp0';
  }

  @override
  String schedulePreviewEarlierHidden(int count) {
    return '$count earlier';
  }

  @override
  String schedulePreviewLaterHidden(int count) {
    return '$count more';
  }

  @override
  String get schedulePreviewViewFull => 'View full schedule';

  @override
  String get schedulePreviewOnTrack => 'On track';

  @override
  String schedulePreviewToRevisit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count readings to revisit',
      one: '1 reading to revisit',
    );
    return '$_temp0';
  }

  @override
  String schedulePreviewSummary(int count, String pace) {
    return '$count readings · $pace';
  }

  @override
  String schedulePreviewDateRange(String start, String end, String year) {
    return '$start – $end, $year';
  }

  @override
  String scheduleViewPaceWeekly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count readings each week',
      one: '1 reading each week',
    );
    return '$_temp0';
  }

  @override
  String scheduleViewPaceDaily(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count readings a day',
      one: '1 reading a day',
    );
    return '$_temp0';
  }

  @override
  String get scheduleViewToday => 'Today';

  @override
  String get scheduleViewThisWeek => 'This week';

  @override
  String get scheduleViewCurrent => 'Current';

  @override
  String get scheduleViewJumpToToday => 'Jump to today';

  @override
  String get scheduleViewJumpToCurrent => 'Jump to current';

  @override
  String get scheduleViewScrollToTop => 'Scroll to top';

  @override
  String scheduleViewProgress(int done, int total) {
    return '$done of $total read';
  }

  @override
  String get scheduleViewCatchUpTitle => 'Catch up at your own pace';

  @override
  String get scheduleViewCatchUpBody =>
      'These are still here whenever you\'re ready — in any order, no rush.';

  @override
  String scheduleViewToRevisit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count readings to revisit',
      one: '1 reading to revisit',
    );
    return '$_temp0';
  }

  @override
  String get scheduleViewCatchUpHint =>
      'Tap any day below to mark it read — in any order.';

  @override
  String get scheduleViewJump => 'Jump';

  @override
  String get scheduleViewInStep => 'You\'re in step with your group.';

  @override
  String get scheduleViewFullSchedule => 'Full schedule';

  @override
  String get scheduleViewTapToMark => 'Tap a day to mark it';

  @override
  String get scheduleViewEmpty => 'Choose books to generate a schedule.';

  @override
  String get scheduleViewMarkMonth => 'Mark month';

  @override
  String scheduleViewWithGroupCaption(String label) {
    return '$label · WITH GROUP';
  }

  @override
  String get scheduleViewToRevisitCaption => 'TO REVISIT';

  @override
  String get scheduleViewReadCaption => 'Read';

  @override
  String get bookPickerTitle => 'Choose books';

  @override
  String get bookPickerClear => 'Clear';

  @override
  String get bookPickerClose => 'Close';

  @override
  String get bookPickerSearchHint => 'Find a book';

  @override
  String get bookPickerSectionLaw => 'The Law';

  @override
  String get bookPickerSectionHistory => 'History';

  @override
  String get bookPickerSectionPoetry => 'Poetry';

  @override
  String get bookPickerSectionProphets => 'Prophets';

  @override
  String get bookPickerSectionGospelsActs => 'Gospels and Acts';

  @override
  String get bookPickerSectionPaulsLetters => 'Paul\'s letters';

  @override
  String get bookPickerSectionOtherLetters => 'Other letters and Revelation';

  @override
  String get bookPickerSetOldTestament => 'Old Testament';

  @override
  String get bookPickerSetNewTestament => 'New Testament';

  @override
  String get bookPickerSetGospels => 'Gospels';

  @override
  String bookPickerBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books',
      one: '1 book',
    );
    return '$_temp0';
  }

  @override
  String bookPickerChapterCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters',
      one: '1 chapter',
    );
    return '$_temp0';
  }

  @override
  String bookPickerSelectionSummary(String books, String chapters) {
    return '$books · $chapters';
  }

  @override
  String get bookPickerBibleOrder => 'Read in Bible order';

  @override
  String get bookPickerDone => 'Done';

  @override
  String get bookPickerRemoveAll => 'Remove all';

  @override
  String get bookPickerAddAll => 'Add all';

  @override
  String get createPlanNameGroupPrompt => 'Please name your group.';

  @override
  String get createPlanEnterTitlePrompt => 'Please enter a plan title.';

  @override
  String createPlanErrorSaving(String error) {
    return 'Error saving plan: $error';
  }

  @override
  String createPlanErrorCreating(String error) {
    return 'Error creating plan: $error';
  }

  @override
  String get createPlanFullScheduleTitle => 'Full Schedule';

  @override
  String get createPlanPreviewTitle => 'Preview';

  @override
  String createPlanStartToday(String date) {
    return 'Today, $date';
  }

  @override
  String get createPlanEditTitle => 'Edit plan';

  @override
  String get createPlanNewTitle => 'New plan';

  @override
  String get createPlanSectionAudience => 'Who\'s reading';

  @override
  String get createPlanSectionName => 'Name';

  @override
  String get createPlanSectionWhatToRead => 'What to read';

  @override
  String get createPlanSectionPace => 'Pace';

  @override
  String get createPlanSectionDayOne => 'Day one';

  @override
  String get createPlanSaveChanges => 'Save changes';

  @override
  String get createPlanStartGroupPlan => 'Start group plan';

  @override
  String get createPlanStartPlan => 'Start plan';

  @override
  String get createPlanJustYou => 'Just you';

  @override
  String get createPlanJustYouSubtitle => 'Your own pace and progress';

  @override
  String get createPlanWithGroup => 'With a group';

  @override
  String get createPlanWithGroupSubtitle => 'One shared schedule for everyone';

  @override
  String get createPlanInviteNote =>
      'After you start, you\'ll get a link and code to invite people.';

  @override
  String get createPlanGroupNameHint => 'e.g., Thursday morning group';

  @override
  String get createPlanTitleHint => 'e.g., Daily Walk';

  @override
  String get createPlanGroupNameHelper =>
      'Members see this as the group\'s name.';

  @override
  String get createPlanInOrder => 'In order';

  @override
  String get createPlanInOrderSubtitle => 'Genesis to Revelation';

  @override
  String get createPlanBalanced => 'Balanced';

  @override
  String get createPlanBalancedSubtitle => 'Old and New Testament each day';

  @override
  String get createPlanThreeOneNew => '3 in Old, 1 in New';

  @override
  String get createPlanThreeOneNewSubtitle => 'A fixed daily distribution';

  @override
  String get createPlanOldTestament => 'Old Testament';

  @override
  String get createPlanOldTestamentSubtitle => 'Genesis to Malachi';

  @override
  String get createPlanNewTestament => 'New Testament';

  @override
  String get createPlanNewTestamentSubtitle => 'Matthew to Revelation';

  @override
  String get createPlanChooseBooks => 'Choose books';

  @override
  String get createPlanChooseBooksSubtitle => 'Pick exactly what to read';

  @override
  String createPlanBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books',
      one: '1 book',
    );
    return '$_temp0';
  }

  @override
  String createPlanChaptersScheduled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters scheduled',
      one: '1 chapter scheduled',
    );
    return '$_temp0';
  }

  @override
  String createPlanBooksSummary(String books, String chapters) {
    return '$books · $chapters';
  }

  @override
  String get createPlanChangeBooks => 'Change books';

  @override
  String get createPlanPaceBy => 'Pace by';

  @override
  String get createPlanLength => 'Length';

  @override
  String get createPlanChaptersADay => 'Chapters a day';

  @override
  String get createPlanOneChapterFewer => 'One chapter fewer';

  @override
  String get createPlanOneChapterMore => 'One chapter more';

  @override
  String createPlanLengthDays(int count) {
    return '$count days';
  }

  @override
  String get createPlanShorter => 'Shorter';

  @override
  String get createPlanLonger => 'Longer';

  @override
  String get createPlanFixedScheduleNote =>
      'To complete this schedule in one year, you must read three OT chapters on six days and one NT chapter on five days. Choose another schedule type to specify days.';

  @override
  String get createPlanReadingDays => 'Reading days';

  @override
  String get createPlanDayLetterSun => 'S';

  @override
  String get createPlanDayLetterMon => 'M';

  @override
  String get createPlanDayLetterTue => 'T';

  @override
  String get createPlanDayLetterWed => 'W';

  @override
  String get createPlanDayLetterThu => 'T';

  @override
  String get createPlanDayLetterFri => 'F';

  @override
  String get createPlanDayLetterSat => 'S';

  @override
  String get createPlanDaySunday => 'Sunday';

  @override
  String get createPlanDayMonday => 'Monday';

  @override
  String get createPlanDayTuesday => 'Tuesday';

  @override
  String get createPlanDayWednesday => 'Wednesday';

  @override
  String get createPlanDayThursday => 'Thursday';

  @override
  String get createPlanDayFriday => 'Friday';

  @override
  String get createPlanDaySaturday => 'Saturday';

  @override
  String get createPlanStartDate => 'Start date';

  @override
  String createPlanDayLabel(int day) {
    return 'DAY $day';
  }

  @override
  String get createPlanViewFullSchedule => 'View full schedule';

  @override
  String createPlanPreviewLine(int days, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days reading days',
      one: '1 reading day',
    );
    return '$_temp0 · ends $date';
  }

  @override
  String readStatusStreakFreezesLeft(int count) {
    return 'Streak freezes left: $count';
  }

  @override
  String get readStatusAboutStreakFreezes => 'About streak freezes';

  @override
  String get readStatusStreakFreezesInfo =>
      'Each month includes two automatic grace credits to freeze a missed day. Every 15-day streak earns one extra credit.';

  @override
  String get readStatusOk => 'OK';

  @override
  String catchUpReadingsBehind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count readings behind',
      one: '1 reading behind',
    );
    return '$_temp0';
  }

  @override
  String get catchUpOnTrack => 'You\'re on track';

  @override
  String get catchUpViewSchedule => 'View your schedule';

  @override
  String get catchUpBehindSubtitle => 'Catch up in any order — no rush';

  @override
  String readThroughSemanticsLabel(String scope, String ordinal) {
    return 'You finished the $scope for the $ordinal time';
  }

  @override
  String readThroughLapEyebrow(String scope, int lap) {
    return '$scope · LAP $lap';
  }

  @override
  String get readThroughKeepIt => 'Keep it';

  @override
  String get readThroughTheOldTestament => 'The Old Testament';

  @override
  String get readThroughTheNewTestament => 'The New Testament';

  @override
  String readThroughHeadline(String what, String lapKey, int lap) {
    String _temp0 = intl.Intl.selectLogic(
      lapKey,
      {
        'first': '$what,\nall the way through.',
        'second': '$what,\na second time.',
        'third': '$what,\na third time.',
        'fourth': '$what,\nfor the fourth time.',
        'fifth': '$what,\nfor the fifth time.',
        'sixth': '$what,\nfor the sixth time.',
        'seventh': '$what,\nfor the seventh time.',
        'eighth': '$what,\nfor the eighth time.',
        'ninth': '$what,\nfor the ninth time.',
        'tenth': '$what,\nfor the tenth time.',
        'other': '$what,\nfor the ${lap}th time.',
      },
    );
    return '$_temp0';
  }

  @override
  String get readThroughOneMoreTime => 'That is one more time through.';

  @override
  String readThroughSoloFooter(int count, String label) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more times through the $label and they make whole Bibles.',
      one: 'One more $label and it makes a whole Bible.',
    );
    return '$_temp0';
  }

  @override
  String get readThroughScopeOldTestament => 'Old Testament';

  @override
  String get readThroughScopeNewTestament => 'New Testament';

  @override
  String get readThroughScopeWholeBible => 'Whole Bible';

  @override
  String readThroughOrdinal(int n, String suffix) {
    String _temp0 = intl.Intl.selectLogic(
      suffix,
      {
        'st': '${n}st',
        'nd': '${n}nd',
        'rd': '${n}rd',
        'th': '${n}th',
        'other': '$n',
      },
    );
    return '$_temp0';
  }

  @override
  String readThroughWholeBibleEyebrow(String ordinal) {
    return 'AND YOUR $ordinal WHOLE BIBLE';
  }

  @override
  String get readThroughPairedOff => 'The two testaments have paired off.';

  @override
  String readThroughTally(int nt, int ot, int bible) {
    String _temp0 = intl.Intl.pluralLogic(
      nt,
      locale: localeName,
      other: '$nt New Testaments',
      one: '1 New Testament',
    );
    String _temp1 = intl.Intl.pluralLogic(
      bible,
      locale: localeName,
      other: '$bible complete times',
      one: 'one complete time',
    );
    return '$_temp0, $ot Old — that makes $_temp1 through.';
  }

  @override
  String get readThroughSkeletonTimesThrough => 'Times through';

  @override
  String get nudgePresetThinkingOfYou =>
      'Thinking of you today — no pressure, just glad you’re in this with us.';

  @override
  String get nudgePresetSavedYouASeat =>
      'We saved you a seat at the table. Read along whenever you’re ready.';

  @override
  String get nudgePresetGentleWave =>
      'Just a gentle wave hello. The Word keeps — and so do we.';

  @override
  String nudgeAlreadySent(String name) {
    return 'You’ve already nudged $name today.';
  }

  @override
  String get nudgeSendFailed => 'Couldn’t send your nudge. Please try again.';

  @override
  String nudgeSentTo(String name) {
    return 'Nudge sent to $name';
  }

  @override
  String get nudgeSentBody =>
      'A gentle note just landed. No pressure on them — or you.';

  @override
  String get nudgeDone => 'Done';

  @override
  String nudgeTitle(String name) {
    return 'Nudge $name';
  }

  @override
  String get nudgeSubtitle => 'Send an encouraging hello';

  @override
  String get nudgeExplainer =>
      'A nudge is a soft tap on the shoulder — never a reminder of what they missed.';

  @override
  String get nudgeSending => 'Sending…';

  @override
  String get nudgeSend => 'Send nudge';

  @override
  String burstUndoReadingsMarked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count readings marked as read',
      one: 'Reading marked as read',
    );
    return '$_temp0';
  }

  @override
  String get burstUndoUndo => 'Undo';

  @override
  String get statusRefreshRefreshing => 'Refreshing...';

  @override
  String get statusRefreshSuccess => 'Refreshed successfully';

  @override
  String get statusRefreshFailed => 'Refresh failed';

  @override
  String get statusRefreshRelease => 'Release to refresh';

  @override
  String get statusRefreshPull => 'Pull to refresh';

  @override
  String get syncSheetTitle => 'You finished today\'s reading';

  @override
  String get syncSheetSubtitle => 'One question, just this once';

  @override
  String get syncSheetBody =>
      'When you finish a reading from a plan, should it also count as showing up for the day? Your daily habit can stand on its own — this just saves you the second tap. (Marking “I read today” on its own never moves a plan.)';

  @override
  String get syncSheetSettingsHint =>
      'You can change this anytime in Settings › Reading counts as showing up.';

  @override
  String get syncSheetConfirm => 'Yes, count it as showing up';

  @override
  String get syncSheetKeepSeparate => 'Keep them separate';

  @override
  String get ambientSyncSavedLocallySemantics =>
      'Changes saved locally, offline';

  @override
  String get ambientSyncAllSyncedSemantics => 'All changes synced';

  @override
  String get ambientSyncSavedLocally => 'Saved locally';

  @override
  String get ambientSyncAllSynced => 'All synced';

  @override
  String get syncingIndicatorSyncing => 'Syncing...';

  @override
  String get checkInTitle => 'Did you read today?';

  @override
  String get checkInIRead => 'I READ';

  @override
  String checkInDaysShownUp(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'days shown up',
    );
    return '$_temp0';
  }

  @override
  String get checkInThankYou => 'Thank you for being here';

  @override
  String get checkInDone => 'Done';

  @override
  String get checkInDismiss => 'Dismiss check-in';

  @override
  String get homeUndoDailyReadingFailed =>
      'Failed to undo daily reading. Please try again.';

  @override
  String get homeMarkReadingFailed =>
      'Failed to mark reading. Please try again.';

  @override
  String get homeUpdateReadingFailed =>
      'Failed to update reading. Please try again.';

  @override
  String get homeLikeReadingFailed =>
      'Failed to like reading. Please try again.';

  @override
  String get homeUnlikeReadingFailed =>
      'Failed to unlike reading. Please try again.';

  @override
  String homeDateEyebrow(String weekday, String month, int day) {
    return '$weekday · $month $day';
  }

  @override
  String get homeGreetingMorning => 'Good morning';

  @override
  String get homeGreetingAfternoon => 'Good afternoon';

  @override
  String get homeGreetingEvening => 'Good evening';

  @override
  String get homeUserNotSignedIn => 'User not signed in.';

  @override
  String get homeTodaysReading => 'Today’s reading';

  @override
  String get homeSchedule => 'Schedule';

  @override
  String get homeInStepWithGroup => 'In step with your group';

  @override
  String get homeOnTrack => 'You\'re on track';

  @override
  String get homeAlsoCountsAsShowingUp => 'Also counts as showing up today';

  @override
  String homeDoneOfTotalRead(int done, int total) {
    return '$done of $total read';
  }

  @override
  String homeReadConfirmation(String reference) {
    return 'Read · $reference';
  }

  @override
  String get homeMarkAsRead => 'Mark as read';

  @override
  String homeTogether(String name) {
    return '$name · together';
  }

  @override
  String get homeRestDay => 'Rest day';

  @override
  String get homeViewSchedule => 'View schedule';

  @override
  String get homeReadWithYourGroupAction => 'Read with your group';

  @override
  String get homeReadWithYourGroupDone => 'Read with your group';

  @override
  String get homePlanEndedFinishAtYourPace =>
      'Plan ended · finish at your pace';

  @override
  String homeEndedOn(String date) {
    return 'ended $date';
  }

  @override
  String homeWrapUpBody(int remaining, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other:
          '$remaining readings left of $total. The window closed, but it stays here until you finish — no rush.',
      one:
          '1 reading left of $total. The window closed, but it stays here until you finish — no rush.',
    );
    return '$_temp0';
  }

  @override
  String get homeKeepReading => 'Keep reading';

  @override
  String get homeAdjustPace => 'Adjust pace';

  @override
  String homeMiniStatusWithRef(String lead, String reference) {
    return '$lead · $reference';
  }

  @override
  String get homeMiniStatusToday => 'Today';

  @override
  String homeMiniStatusBehind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count behind',
    );
    return '$_temp0';
  }

  @override
  String homeMiniStatusEnded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ended · $count readings left',
      one: 'Ended · 1 reading left',
    );
    return '$_temp0';
  }

  @override
  String get homeMiniStatusOnTrack => 'On track';

  @override
  String get homeStartReadingPlan => 'Start a reading plan';

  @override
  String get homeStartReadingPlanSubtitle =>
      'Optional — a gentle rhythm to read by, on your own or together.';

  @override
  String get homePresenceBeFirst => 'Be the first to read this';

  @override
  String homePresenceReadToday(String names, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$names read today',
    );
    return '$_temp0';
  }

  @override
  String homePresenceReadTodayWithOthers(String names, int others) {
    String _temp0 = intl.Intl.pluralLogic(
      others,
      locale: localeName,
      other: '$names & $others others read today',
      one: '$names & 1 other read today',
    );
    return '$_temp0';
  }

  @override
  String get bibleProgressTitle => 'Bible Library';

  @override
  String get bibleProgressCategoryPentateuch => 'Pentateuch';

  @override
  String get bibleProgressCategoryHistory => 'History';

  @override
  String get bibleProgressCategoryPoetry => 'Poetry';

  @override
  String get bibleProgressCategoryProphecy => 'Prophecy';

  @override
  String get bibleProgressCategoryGospelsActs => 'Gospels & Acts';

  @override
  String get bibleProgressCategoryEpistles => 'Epistles';

  @override
  String bibleProgressBooksThisLap(int count) {
    return '$count of 66 books this lap.';
  }

  @override
  String get bibleProgressReadThisLap => 'Read this lap';

  @override
  String get bibleProgressReadEarlierLap => 'Read in an earlier lap';

  @override
  String get bibleProgressNotReadYet => 'Not read yet';

  @override
  String bibleProgressLapHeader(int oldLap, int newLap) {
    return 'OLD TESTAMENT LAP $oldLap  ·  NEW TESTAMENT LAP $newLap';
  }

  @override
  String bibleProgressWholeBibleCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Been all the way through $count times',
      one: 'Been all the way through once',
      zero: 'Working through it',
    );
    return '$_temp0';
  }

  @override
  String get bibleProgressOf66Books => 'of 66 books';

  @override
  String get planDetailWhenStart => 'When would you like to start?';

  @override
  String get planDetailStartToday => 'Start Today';

  @override
  String get planDetailStartJan1 => 'Start on January 1st';

  @override
  String get planDetailStartJan1Subtitle => 'Catch up or join late';

  @override
  String get planDetailPickDate => 'Pick a Date';

  @override
  String get planDetailPickDateSubtitle => 'Choose a custom start date';

  @override
  String get planDetailCadenceToday => 'Today';

  @override
  String get planDetailCadenceThisWeek => 'This week';

  @override
  String get planDetailSharedPlan => 'Shared plan';

  @override
  String planDetailReadersOnSchedule(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count readers on this schedule',
      one: '1 reader on this schedule',
    );
    return '$_temp0';
  }

  @override
  String get planDetailAdjustPace => 'Adjust pace';

  @override
  String planDetailError(String error) {
    return 'Error: $error';
  }

  @override
  String get planDetailNoSchedule => 'No schedule available';

  @override
  String get planDetailReadStatusFailed => 'Failed to update read status';

  @override
  String get planDetailProgressFailed =>
      'Failed to update progress. Please try again.';

  @override
  String get planDetailStartThisPlan => 'Start This Plan';

  @override
  String get planDetailFullSchedule => 'Full Schedule';

  @override
  String planDetailDayNumber(int day) {
    return 'Day $day';
  }

  @override
  String planDetailWithYourGroup(String cadence) {
    return '$cadence · with your group';
  }

  @override
  String get planDetailBeFirst => 'Be the first to read this';

  @override
  String planDetailPresenceOne(String name) {
    return '$name have read';
  }

  @override
  String planDetailPresenceTwo(String first, String second) {
    return '$first, $second have read';
  }

  @override
  String planDetailPresenceMore(String first, String second, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count others',
      one: '1 other',
    );
    return '$first, $second & $_temp0 have read';
  }

  @override
  String get planDetailReadWithGroup => 'I read this with the group';

  @override
  String get planDetailReadWithGroupToday => 'You read with your group today.';

  @override
  String get planDetailUndo => 'Undo';

  @override
  String get plansHubPinFailed => 'Couldn\'t update your pin';

  @override
  String plansHubDeletePlanTitle(String title) {
    return 'Delete “$title”?';
  }

  @override
  String get plansHubDeletePlanBody =>
      'This removes the plan from your reading list. Chapters you already read stay in your history.';

  @override
  String get plansHubCancel => 'Cancel';

  @override
  String get plansHubDelete => 'Delete';

  @override
  String get plansHubLeave => 'Leave';

  @override
  String plansHubDeletePlanFailed(String title) {
    return 'Failed to delete \"$title\". Please try again.';
  }

  @override
  String plansHubDeleteGroupTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String plansHubLeaveGroupTitle(String name) {
    return 'Leave “$name”?';
  }

  @override
  String get plansHubDeleteGroupBody =>
      'The plan ends for everyone and is removed from their reading list. Chapters already read stay in everyone’s reading history.';

  @override
  String get plansHubLeaveGroupBody => 'The plan carries on for everyone else.';

  @override
  String plansHubDeleteGroupFailed(String name) {
    return 'Failed to delete \"$name\". Please try again.';
  }

  @override
  String plansHubLeaveGroupFailed(String name) {
    return 'Failed to leave \"$name\". Please try again.';
  }

  @override
  String get plansHubOnYourOwn => 'On your own';

  @override
  String get plansHubTogether => 'Together';

  @override
  String get plansHubOnTrack => 'You\'re on track';

  @override
  String get plansHubContinue => 'Continue';

  @override
  String get plansHubAdjustPace => 'Adjust pace';

  @override
  String get plansHubEditPlan => 'Edit plan';

  @override
  String get plansHubDeletePlan => 'Delete plan';

  @override
  String get plansHubLeavePlan => 'Leave plan';

  @override
  String get plansHubMembersAndInvites => 'Members and invites';

  @override
  String plansHubReadingTogether(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Reading together · $count members',
      one: 'Reading together · 1 member',
    );
    return '$_temp0';
  }

  @override
  String get plansHubInStepWithGroup => 'In step with your group';

  @override
  String get plansHubPrimaryOnHome => 'Primary on Home';

  @override
  String plansHubPercentComplete(int percent) {
    return '$percent% complete';
  }

  @override
  String plansHubDoneOfTotal(int done, int total) {
    return '$done of $total read';
  }

  @override
  String get plansHubEnroll => 'Enroll in a new plan';

  @override
  String get plansHubEmptyTitle => 'No active plans yet';

  @override
  String get plansHubEmptyBody =>
      'Start a plan to give your reading a gentle rhythm.';

  @override
  String get plansHubUnpin => 'Unpin from Home';

  @override
  String get plansHubPin => 'Pin as Home primary';

  @override
  String get plansHubMoreActions => 'More actions';

  @override
  String get plansHubDueToday => 'Due today';

  @override
  String get plansHubEnded => 'Ended';

  @override
  String get plansHubNoOneRead => 'No one has read yet';

  @override
  String plansHubPresenceOne(String name) {
    return '$name read';
  }

  @override
  String plansHubPresenceTwo(String first, String second) {
    return '$first, $second read';
  }

  @override
  String plansHubPresenceMore(String first, String second, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count others',
      one: '1 other',
    );
    return '$first, $second & $_temp0 read';
  }

  @override
  String get consistencyCalendarTitle => 'Showing up';

  @override
  String get consistencyCalendarPreviousMonth => 'Previous month';

  @override
  String get consistencyCalendarNextMonth => 'Next month';

  @override
  String get consistencyCalendarMissed => 'Missed';

  @override
  String get consistencyCalendarRead => 'Read';

  @override
  String consistencyCalendarDayLabel(String date, String status) {
    return '$date, $status';
  }

  @override
  String consistencyCalendarTodayLabel(String label) {
    return '$label (Today)';
  }

  @override
  String consistencyCardDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get consistencyCardCurrentStreak => 'Current streak';

  @override
  String consistencyCardShownUpIn(String month) {
    return 'Shown up in $month';
  }

  @override
  String get readThroughCardTitle => 'Times through';

  @override
  String get readThroughCardWholeBible => 'Whole Bible';

  @override
  String get readThroughCardOldTestament => 'Old Testament';

  @override
  String get readThroughCardNewTestament => 'New Testament';

  @override
  String get readThroughCardEmpty => 'Finish a testament and it lands here.';

  @override
  String readThroughCardLapPercent(int percent) {
    return 'Current lap $percent percent';
  }

  @override
  String get readThroughCardLibrary => 'Library';

  @override
  String get journeyEyebrow => 'Keep going';

  @override
  String get journeyTitle => 'Path';

  @override
  String get journeyNewPlan => 'New plan';

  @override
  String get journeyConsistencySection => 'Consistency';

  @override
  String get journeyReadThroughsSection => 'Read-throughs';

  @override
  String get journeyRhythmSection => 'Your rhythm';

  @override
  String rhythmUsualTime(String time) {
    return 'Around $time';
  }

  @override
  String get rhythmUsualTimeLabel => 'Your usual reading time';

  @override
  String get rhythmVaried => 'Different times of day';

  @override
  String get rhythmVariedLabel => 'Your readings don’t gather around one hour';

  @override
  String get rhythmTimePending =>
      'Your usual time will show here after a week of reading.';

  @override
  String rhythmReminderAt(String time) {
    return 'Your reminder comes at $time.';
  }

  @override
  String rhythmReminderNow(String time) {
    return 'Your reminder now comes at $time.';
  }

  @override
  String get rhythmReminderOffer =>
      'Want a reminder just before you usually read?';

  @override
  String rhythmReminderMove(String time) {
    return 'Move it to $time';
  }

  @override
  String rhythmReminderSet(String time) {
    return 'Remind me at $time';
  }

  @override
  String rhythmReminderWeb(String time) {
    return 'Reminders are set in the phone app. $time would suit you.';
  }

  @override
  String rhythmDaysAWeek(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'About $count days a week',
      one: 'About 1 day a week',
    );
    return '$_temp0';
  }

  @override
  String get rhythmAlmostEveryDay => 'Almost every day';

  @override
  String get rhythmEveryDay => 'Every day';

  @override
  String get rhythmLastWeeks => 'Over the last 8 weeks';

  @override
  String rhythmSince(String date) {
    return 'Since $date';
  }

  @override
  String rhythmSteadiestDay(String day) {
    return 'You’re steadiest on $day.';
  }

  @override
  String rhythmSteadiestDays(String first, String second) {
    return 'You’re steadiest on $first and $second.';
  }

  @override
  String rhythmBestMonth(int count, String month) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days in $month',
      one: '1 day in $month',
    );
    return '$_temp0';
  }

  @override
  String get rhythmBestMonthLabel => 'Your personal best month';

  @override
  String get rhythmBestMonthSoFar => 'Your personal best month so far';

  @override
  String rhythmBestMonthWithCurrent(String month, int count) {
    return 'Your personal best month. $month so far: $count.';
  }

  @override
  String rhythmDaysIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days in',
      one: '1 day in',
      zero: 'Your rhythm starts here',
    );
    return '$_temp0';
  }

  @override
  String get rhythmDaysInLabel => 'Your rhythm is taking shape';

  @override
  String get adjustPaceFinishMovesLater => 'Finish moves later';

  @override
  String get adjustPaceFinishStays => 'Finish stays where it is';

  @override
  String adjustPaceChaptersADay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters',
      one: '1 chapter',
    );
    return '$_temp0 a reading day';
  }

  @override
  String get adjustPaceDayOneToday => 'Day one becomes today';

  @override
  String adjustPacePreviewWithEnd(String base, String date) {
    return '$base · ends $date';
  }

  @override
  String get adjustPaceEffectStretch =>
      'Nothing is marked missed — the days you missed stop being scheduled.';

  @override
  String adjustPaceEffectKeepFinish(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count completed days stay read; the rest spread evenly.',
      one: '1 completed day stays read; the rest spread evenly.',
    );
    return '$_temp0';
  }

  @override
  String adjustPaceEffectChaptersPerDay(int count, int perDay) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count completed days stay read; remaining chapters read at $perDay a reading day.',
      one:
          '1 completed day stays read; remaining chapters read at $perDay a reading day.',
    );
    return '$_temp0';
  }

  @override
  String get adjustPaceEffectBeginAgain =>
      'Your Showing-up record stays. The plan starts over from today.';

  @override
  String adjustPaceChPerDay(String value) {
    return '$value ch/day';
  }

  @override
  String get adjustPaceStretchTitle => 'Stretch it out';

  @override
  String adjustPaceStretchBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reading days',
      one: 'reading day',
    );
    return 'Take the pressure off: the $_temp0 you are behind move ahead, and the finish moves later.';
  }

  @override
  String get adjustPaceKeepFinishTitle => 'Keep the finish';

  @override
  String get adjustPaceKeepFinishBody =>
      'Catch up by reading a little more each reading day until the end date.';

  @override
  String get adjustPaceChaptersTitle => 'Set chapters a day';

  @override
  String get adjustPaceChaptersBody =>
      'Read a set number of chapters each reading day until the plan is complete.';

  @override
  String get adjustPaceBeginAgainTitle => 'Begin again';

  @override
  String get adjustPaceBeginAgainBody =>
      'Start over from today with the same readings.';

  @override
  String get adjustPaceTitle => 'Adjust pace';

  @override
  String adjustPaceIntro(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: 'a day',
    );
    return 'You are $_temp0 behind. Pick how the plan should bend — none of them erase what you have read.';
  }

  @override
  String get adjustPaceSharedNote =>
      'This is a shared plan — your change updates the schedule for everyone in the group.';

  @override
  String get adjustPacePreviewChanges => 'Preview changes';

  @override
  String get adjustPaceDecrease => 'Decrease chapters per day';

  @override
  String get adjustPaceIncrease => 'Increase chapters per day';

  @override
  String adjustPaceChaptersPerDayValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chapters / day',
      one: '1 chapter / day',
    );
    return '$_temp0';
  }

  @override
  String get adjustPaceReviewTitle => 'Review adjustment';

  @override
  String get adjustPaceRecordKeptReset =>
      'Showing-up record kept · Schedule resets';

  @override
  String adjustPaceReadingsKept(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count completed readings kept',
      one: '1 completed reading kept',
    );
    return '$_temp0';
  }

  @override
  String get adjustPaceSchedulePreview => 'Schedule preview';

  @override
  String get adjustPaceBack => 'Back';

  @override
  String get adjustPaceConfirm => 'Confirm & apply';

  @override
  String get adjustPaceComparisonTitle => 'Timeline & pace comparison';

  @override
  String get adjustPacePreviousPace => 'Previous pace';

  @override
  String get adjustPaceNewPace => 'New pace';

  @override
  String get adjustPacePreviousFinish => 'Previous finish';

  @override
  String get adjustPaceNewFinish => 'New finish';

  @override
  String adjustPaceAppliedPersonal(String title) {
    return 'Pace adjusted for \"$title\"';
  }

  @override
  String get adjustPaceFailed => 'Failed to adjust pace. Please try again.';

  @override
  String get adjustPaceRescheduledGroup => 'Rescheduled group plan';

  @override
  String adjustPaceRescheduledGroupNamed(String name) {
    return 'Rescheduled group plan for \"$name\"';
  }

  @override
  String get readLogViewRemoveAmenFailed =>
      'Failed to remove your Amen. Please try again.';

  @override
  String get readLogViewAmenSent => 'Amen sent';

  @override
  String get readLogViewSendAmenFailed =>
      'Failed to send your Amen. Please try again.';

  @override
  String get readLogViewLoadError =>
      'Unable to load today\'s readers.\nPlease check your connection.';

  @override
  String get readLogViewSignInTitle => 'Sign in to see who\'s reading today';

  @override
  String get readLogViewSignInBody => 'Join a group and encourage others.';

  @override
  String get readLogViewEmptyTitle => 'Be the first light today';

  @override
  String get readLogViewEmptyBody =>
      'Read your passage and be an encouragement to others.';

  @override
  String get communityReadingPlanDefault => 'Bible reading plan';

  @override
  String communityReadingBook(String book) {
    return 'Reading $book';
  }

  @override
  String communityReadingBookMore(String book, int count) {
    return 'Reading $book +$count more';
  }

  @override
  String get communityEyebrow => 'Together';

  @override
  String get communityTitle => 'Circle';

  @override
  String get communityInviteAction => 'Invite';

  @override
  String get communityFilterEveryone => 'Everyone';

  @override
  String get communityAmenRemoveError =>
      'Couldn\'t remove your Amen. Please try again.';

  @override
  String get communityAmenSendError =>
      'Couldn\'t send your Amen. Please try again.';

  @override
  String get communityReaderFallback => 'Reader';

  @override
  String get communityYou => 'You';

  @override
  String communityStatusShownUp(String name) {
    return '$name, shown up today';
  }

  @override
  String communityStatusNotYet(String name) {
    return '$name, not yet today';
  }

  @override
  String communityStatusNotYetNudge(String name) {
    return '$name, not yet today. Nudge';
  }

  @override
  String get communityFeedToday => 'TODAY';

  @override
  String get communityFeedYesterday => 'YESTERDAY';

  @override
  String get communityFeedDayFormat => 'EEEE, MMM d';

  @override
  String get communityFeedEmptyTitle => 'No updates yet today';

  @override
  String get communityFeedEmptyBody =>
      'When someone in your Circle reads, it shows up here.';

  @override
  String get communityFeedEnd => 'That\'s the week';

  @override
  String communityFeedFinishedOldTestament(String name) {
    return '$name finished the Old Testament';
  }

  @override
  String communityFeedFinishedNewTestament(String name) {
    return '$name finished the New Testament';
  }

  @override
  String communityFeedFinishedWholeBible(String name) {
    return '$name finished the Whole Bible';
  }

  @override
  String communityFeedRead(String name, String reading) {
    return '$name read $reading';
  }

  @override
  String communityFeedShowedUp(String name) {
    return '$name showed up';
  }

  @override
  String get communityFeedYouLower => 'you';

  @override
  String communityFeedNamesTwo(String first, String second) {
    return '$first and $second';
  }

  @override
  String communityFeedNamesThree(String first, String second, String third) {
    return '$first, $second and $third';
  }

  @override
  String communityFeedNamesMany(String first, String second, int count) {
    return '$first, $second and $count others';
  }

  @override
  String communityFeedGroupedRead(String who) {
    return '$who read';
  }

  @override
  String communityFeedGroupedReadToday(String who) {
    return '$who read today';
  }

  @override
  String get communityMilestoneLabel => 'MILESTONE';

  @override
  String get communityAmen => 'Amen';

  @override
  String communityAmenWithCount(int count) {
    return 'Amen, $count';
  }

  @override
  String get communityShareWhichCode => 'Share which group\'s code?';

  @override
  String get communityBringPeopleIn => 'Bring people in';

  @override
  String get communityShareCode => 'Share a code';

  @override
  String get communityHaveCode => 'Have a code?';

  @override
  String get communityFindGroup => 'Find a group';

  @override
  String get communityCreateGroup => 'Create a group';

  @override
  String get communityYourGroups => 'YOUR GROUPS';

  @override
  String communityMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String get groupMembersTitle => 'Members';

  @override
  String get groupMembersInvitePeople => 'Invite people';

  @override
  String get groupMembersLoadFailed => 'Failed to load members';

  @override
  String groupMembersHeaderCount(int count) {
    return 'Members · $count';
  }

  @override
  String groupMembersReadTodayCount(int count) {
    return '$count read today';
  }

  @override
  String get groupMembersYou => 'You';

  @override
  String get groupMembersMemberFallback => 'Member';

  @override
  String get groupMembersMemberLower => 'member';

  @override
  String get groupMembersReadToday => 'Read today';

  @override
  String get groupMembersNotYetToday => 'Not yet today';

  @override
  String groupMembersManageTooltip(String name) {
    return 'Manage $name';
  }

  @override
  String groupMembersPendingCount(int count) {
    return 'Pending · $count';
  }

  @override
  String get groupMembersCancel => 'Cancel';

  @override
  String get groupMembersReaderFallback => 'Reader';

  @override
  String get groupMembersCancelInviteError => 'Couldn’t cancel the invite';

  @override
  String get groupMembersSendNudge => 'Send a nudge';

  @override
  String get groupMembersMakeAdmin => 'Make admin';

  @override
  String get groupMembersRemoveAdmin => 'Remove admin role';

  @override
  String get groupMembersTransferOwnership => 'Transfer ownership';

  @override
  String get groupMembersRemoveFromGroup => 'Remove from group';

  @override
  String get groupMembersTransferTitle => 'Transfer ownership?';

  @override
  String groupMembersTransferBody(String name) {
    return '$name will become the owner and you’ll become an admin. This can’t be undone by you alone.';
  }

  @override
  String get groupMembersThisMember => 'This member';

  @override
  String get groupMembersTransferConfirm => 'Transfer';

  @override
  String get groupMembersRemoveTitle => 'Remove member?';

  @override
  String groupMembersRemoveBody(String name) {
    return '$name will be removed from the group.';
  }

  @override
  String get groupMembersRemoveConfirm => 'Remove';

  @override
  String get groupMembersRemoveChangeCode => 'Change the join code too';

  @override
  String get groupMembersRemoveChangeCodeDetail =>
      'Codes and links you’ve already shared will stop working.';

  @override
  String get groupMembersRemoveCodeFailed =>
      'Member removed, but the join code couldn’t be changed. Try again from Invite people.';

  @override
  String get groupMembersGenericError =>
      'Something went wrong. Please try again.';

  @override
  String get groupMembersRoleOwner => 'Owner';

  @override
  String get groupMembersRoleAdmin => 'Admin';

  @override
  String get groupMembersShareLinkOrCode => 'Share a link or code';

  @override
  String get groupMembersGroupSettings => 'Group settings';

  @override
  String get groupMembersGroupSettingsDetail => 'Name, visibility, reschedule';

  @override
  String get groupMembersBadgeOwner => 'OWNER';

  @override
  String get groupMembersBadgeAdmin => 'ADMIN';

  @override
  String get groupMembersNudge => 'Nudge';

  @override
  String get editGroupLoadFailed => 'Failed to load group settings';

  @override
  String get editGroupNameRequired => 'Please name your group.';

  @override
  String get editGroupSaved => 'Group settings saved';

  @override
  String get editGroupSaveFailed => 'Failed to save group settings';

  @override
  String get editGroupDeleteGroup => 'Delete Group';

  @override
  String get editGroupDeleteBody =>
      'The group ends for every member and is removed. Chapters already read stay in everyone’s reading history.';

  @override
  String get editGroupCancel => 'Cancel';

  @override
  String get editGroupDeleteConfirm => 'Delete';

  @override
  String get editGroupDeleted => 'Group deleted';

  @override
  String get editGroupDeleteFailed => 'Failed to delete group';

  @override
  String get editGroupLeaveGroup => 'Leave Group';

  @override
  String get editGroupLeaveBody =>
      'You leave this group. The group stays intact for the other members, and your reading record for it is removed.';

  @override
  String get editGroupLeaveConfirm => 'Leave';

  @override
  String get editGroupLeft => 'You left the group';

  @override
  String get editGroupLeaveFailed => 'Failed to leave group';

  @override
  String get editGroupTitle => 'Group settings';

  @override
  String get editGroupSectionSettings => 'Group Settings';

  @override
  String get editGroupNameLabel => 'Group name';

  @override
  String get editGroupSectionSchedule => 'Schedule';

  @override
  String get editGroupSectionManage => 'Manage group';

  @override
  String get editGroupPublicTitle => 'Public Group';

  @override
  String get editGroupPublicDetail => 'Visible in group search results';

  @override
  String get editGroupReschedule => 'Reschedule';

  @override
  String get editGroupRescheduleDetail => 'Move the dates for every member';

  @override
  String get editGroupSaving => 'Saving...';

  @override
  String get editGroupSaveChanges => 'Save changes';

  @override
  String get shareCodeLoadError =>
      'Could not load the code. Check your connection.';

  @override
  String get shareCodeCopied => 'Code copied';

  @override
  String shareCodeShareText(String groupName, String link) {
    return 'Join my group \"$groupName\" on Bible Reading Challenge: $link';
  }

  @override
  String get shareCodeRegenerateTitle => 'Regenerate code?';

  @override
  String get shareCodeRegenerateBody =>
      'The current code will stop working. Anyone who has it will no longer be able to use it to join.';

  @override
  String get shareCodeCancel => 'Cancel';

  @override
  String get shareCodeRegenerateConfirm => 'Regenerate';

  @override
  String get shareCodeRegenerated =>
      'New code generated — the old one no longer works';

  @override
  String get shareCodeRegenerateFailed =>
      'Could not generate a new code. Try again.';

  @override
  String get shareCodeTitle => 'Share code';

  @override
  String get shareCodeTryAgain => 'Try again';

  @override
  String get shareCodeLabel => 'GROUP JOIN CODE';

  @override
  String shareCodeHint(String groupName) {
    return 'People can enter this code to join $groupName.';
  }

  @override
  String get shareCodeShareLink => 'Share invite link';

  @override
  String get shareCodeCopy => 'Copy code';

  @override
  String get shareCodeRegenerate => 'Regenerate code';

  @override
  String get shareCodeOldStops => 'The old code stops working.';

  @override
  String get shareCodeDone => 'Done';

  @override
  String get joinByCodeTitle => 'Enter a code';

  @override
  String get joinByCodeEmpty => 'Enter the code that was shared with you.';

  @override
  String get joinByCodeLength => 'Group codes are 6 characters.';

  @override
  String get joinByCodeNotFound =>
      'We couldn\'t find a group with that code. Check it and try again.';

  @override
  String get joinByCodeError => 'Something went wrong. Try again.';

  @override
  String joinByCodeJoined(String groupName) {
    return 'You joined $groupName';
  }

  @override
  String get joinByCodeFieldLabel => 'Code';

  @override
  String get joinByCodeFieldHint => '6-character group code';

  @override
  String get joinByCodeFind => 'Find';

  @override
  String get joinByCodeAlreadyMember => 'You\'re already in this group';

  @override
  String get joinByCodeJoin => 'Join group';

  @override
  String get emptyGroupTitle => 'No one here yet';

  @override
  String get emptyGroupBody =>
      'Your Circle is everyone you share a group with.';

  @override
  String get emptyGroupFindSubtitle => 'Join an open group to read together.';

  @override
  String get emptyGroupNoPublic => 'No public groups available at this time.';

  @override
  String get groupCardNoReading => 'No reading today';

  @override
  String groupCardReading(String chapters) {
    return 'Reading: $chapters';
  }

  @override
  String get groupCardNoDailyGoal => 'No Daily Goal';

  @override
  String groupCardDailyGoal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Chapters',
      one: '1 Chapter',
    );
    return 'Daily Goal: Read $_temp0';
  }

  @override
  String groupCardSemantics(String name, String reading, int percent) {
    return 'Group $name, $reading, $percent% complete';
  }

  @override
  String get groupCardGroupGoal => 'Group Goal';

  @override
  String get groupCardViewSchedule => 'View schedule';

  @override
  String groupMembersListCount(int count) {
    return '$count Members';
  }

  @override
  String get groupMembersListNoMembers => 'No members';

  @override
  String get groupMembersListNotYet => 'Not yet';

  @override
  String get groupMembersListCompletedTooltip => 'Completed reading for today';

  @override
  String get groupMembersListNotReadTooltip => 'Has not read today';

  @override
  String feedCardLikesMore(String names, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count others',
      one: '1 other',
    );
    return '$names and $_temp0';
  }

  @override
  String get profileSummaryReaderFallback => 'Reader';

  @override
  String get profileSummaryViewProfile => 'View Profile';

  @override
  String get appCheckErrorMessage =>
      'Bible Read couldn’t be verified, so this didn’t go through. Check your connection and try again.';

  @override
  String get menuButtonTooltip => 'Menu';

  @override
  String get subHeaderBackTooltip => 'Back';

  @override
  String get sunMarkDoneLabel => 'You read today — open check-in';

  @override
  String get sunMarkOpenLabel => 'Open today’s check-in';

  @override
  String get appHeaderOpenMenu => 'Open menu';

  @override
  String get appMenuSettings => 'Settings';

  @override
  String get appMenuDefaultName => 'Reader';

  @override
  String appMenuStreak(int count) {
    return '$count-day streak';
  }

  @override
  String get appMenuKeepShowingUp => 'Keep showing up.';

  @override
  String get accountEmailLabel => 'Email';

  @override
  String get accountPasswordLabel => 'Password';

  @override
  String get accountHidePassword => 'Hide password';

  @override
  String get accountShowPassword => 'Show password';

  @override
  String get loginFormFailed => 'Failed to sign in. Please check credentials.';

  @override
  String get loginFormSignIn => 'Sign In';

  @override
  String get signupFormFailed => 'Failed to sign up. Please try again.';

  @override
  String get signupFormPasswordsMismatch => 'Passwords do not match';

  @override
  String get signupFormConfirmPassword => 'Confirm Password';

  @override
  String get signupFormSignUp => 'Sign Up';

  @override
  String get accountSignInFailed => 'Sign in failed. Please try again.';

  @override
  String get accountContinueWithGoogle => 'Continue with Google';

  @override
  String get guestSheetTitle => 'Read alongside others';

  @override
  String get guestSheetBody =>
      'Sign in to join groups, build streaks, and read alongside others.';

  @override
  String get guestSheetSignInWithEmail => 'Sign in with email';

  @override
  String get guestSheetCreateWithEmail => 'Create an account with email';

  @override
  String get guestSheetPreserved =>
      'Your reading history and streak will be preserved.';

  @override
  String get welcomeTitleLine1 => 'Read Together,\n';

  @override
  String get welcomeTitleLine2 => 'Grow Together';

  @override
  String get welcomeDescription =>
      'Follow a Bible plan with friends and encourage each other every day.';

  @override
  String get welcomeStartReading => 'Start Reading';

  @override
  String get welcomeHaveAccount => 'I already have an account';

  @override
  String get welcomeCreateAccount => 'Create an account';

  @override
  String get authSelectionCancelled =>
      'Sign-in didn\'t finish. Please try again.';

  @override
  String get accountSomethingWentWrong => 'Something went wrong';

  @override
  String get authSelectionTitle => 'Join the Circle';

  @override
  String get authSelectionBody =>
      'Sign up to track your progress and connect with your reading group.';

  @override
  String get authSelectionSignUpWithEmail => 'Sign up with email';

  @override
  String get authSelectionHaveAccount => 'Already have an account? ';

  @override
  String get authSelectionLogIn => 'Log in';

  @override
  String get loginFillAllFields => 'Please fill in all fields';

  @override
  String get accountInvalidEmail => 'Please enter a valid email address';

  @override
  String get loginResetSent => 'Password reset email sent';

  @override
  String get loginResetFailed =>
      'Failed to send reset email. Please try again.';

  @override
  String get loginWelcomeBack => 'Welcome back';

  @override
  String get loginSubtitle => 'Join your circle in daily Scripture reading';

  @override
  String get loginClear => 'Clear';

  @override
  String get loginForgotPasswordLabel => 'Forgot password';

  @override
  String get loginForgotPassword => 'Forgot password?';

  @override
  String get loginOr => 'OR';

  @override
  String get loginNoAccount => 'Don\'t have an account? ';

  @override
  String get loginSignUp => 'Sign up';

  @override
  String get loginResetTitle => 'Reset Password';

  @override
  String get loginResetBody =>
      'Enter your email address to receive a password reset link.';

  @override
  String get loginClearEmail => 'Clear email';

  @override
  String get accountCancel => 'Cancel';

  @override
  String get loginSendLink => 'Send Link';

  @override
  String get signupPasswordTooShort => 'Password must be at least 6 characters';

  @override
  String get signupTitle => 'Create your account';

  @override
  String get signupSubtitle => 'Join a group to start reading together.';

  @override
  String get signupFullName => 'Full name';

  @override
  String get signupClearName => 'Clear name';

  @override
  String get signupTermsPrefix =>
      'By continuing, you confirm you\'re 13 or older and agree to our ';

  @override
  String get signupTermsOfService => 'Terms of Service';

  @override
  String get signupTermsAnd => ' and ';

  @override
  String get signupPrivacyPolicy => 'Privacy Policy';

  @override
  String get signupTermsSuffix => '.';

  @override
  String get signupCreateAccount => 'Create account';

  @override
  String get signupOrContinueWith => 'Or continue with';

  @override
  String get signupSignInWithGoogle => 'Sign in with Google';

  @override
  String get shellNavigation => 'Main';

  @override
  String get shellAccount => 'Your account and settings';

  @override
  String get mainNavToday => 'Today';

  @override
  String get mainNavCircle => 'Circle';

  @override
  String get mainNavPath => 'Path';

  @override
  String get mainNotificationChannelName => 'Notifications';

  @override
  String get settingsUpdatePreferenceFailed => 'Failed to update preference';

  @override
  String get settingsUpdatePreferencesFailed => 'Failed to update preferences';

  @override
  String get settingsAccountDeleted => 'Account deleted successfully';

  @override
  String get settingsDeleteFailed => 'Failed to delete account';

  @override
  String get settingsDeleteDialogTitle => 'Delete account?';

  @override
  String get settingsDeleteDialogBody =>
      'This action is permanent. It will permanently delete all your reading data, reflections, streaks, and remove you from any reading groups. This cannot be undone.';

  @override
  String get settingsDelete => 'Delete';

  @override
  String get settingsDeleteRequiresRecentLogin =>
      'Please sign out and sign in again before deleting your account for security.';

  @override
  String get settingsEmailSignIn => 'Email Sign In';

  @override
  String get settingsEmailSignUp => 'Email Sign Up';

  @override
  String get settingsGuestReader => 'Guest Reader';

  @override
  String get settingsNoName => 'No Name';

  @override
  String get settingsBackUpTitle => 'Back up your reading';

  @override
  String get settingsGuestSession => 'Guest session';

  @override
  String get settingsBackUpBody =>
      'Connect an account to preserve your reading streak across devices and read alongside friends.';

  @override
  String get settingsLinkAccount => 'Sign in / Link account';

  @override
  String get settingsSignOut => 'Sign out';

  @override
  String get settingsAppSection => 'App settings';

  @override
  String get settingsAutoMarkTitle => 'Reading counts as showing up';

  @override
  String get settingsAutoMarkBody =>
      'When you finish a reading from a plan, it also counts as showing up for the day. Marking \"I read today\" on its own never moves a plan.';

  @override
  String get settingsUsageMeasurementTitle => 'Share usage totals';

  @override
  String get settingsUsageMeasurementBody =>
      'Sends a daily app-open count so we can measure whether retention changes help. Totals only — never your readings, reflections, or group names.';

  @override
  String get settingsNotificationsSection => 'Notifications';

  @override
  String get settingsDailyReminder => 'Daily reminder';

  @override
  String settingsReminderAt(String time) {
    return 'A gentle nudge at $time';
  }

  @override
  String get settingsReminderOff => 'Get a gentle nudge to read each day';

  @override
  String get settingsTime => 'Time';

  @override
  String get settingsAmens => 'Amens';

  @override
  String get settingsNudges => 'Nudges';

  @override
  String get settingsCallerReminders => 'Caller reminders';

  @override
  String get editGroupCallSchedule => 'Caller reminders';

  @override
  String get editGroupCallScheduleDetail =>
      'Set a caller and time for each weekday';

  @override
  String get callScheduleTitle => 'Caller reminders';

  @override
  String get callScheduleIntro =>
      'Choose a caller and call time for each weekday. That caller gets a morning reminder and a ready-to-share message on their day.';

  @override
  String get callScheduleWeekdayMonday => 'Monday';

  @override
  String get callScheduleWeekdayTuesday => 'Tuesday';

  @override
  String get callScheduleWeekdayWednesday => 'Wednesday';

  @override
  String get callScheduleWeekdayThursday => 'Thursday';

  @override
  String get callScheduleWeekdayFriday => 'Friday';

  @override
  String get callScheduleWeekdaySaturday => 'Saturday';

  @override
  String get callScheduleWeekdaySunday => 'Sunday';

  @override
  String get callScheduleCallerLabel => 'Caller';

  @override
  String get callScheduleNoCaller => 'No caller';

  @override
  String get callScheduleTimeLabel => 'Call time';

  @override
  String get callScheduleSave => 'Save schedule';

  @override
  String get callScheduleSaved => 'Caller schedule saved';

  @override
  String get callScheduleSaveFailed => 'Failed to save caller schedule';

  @override
  String get callScheduleMembersLoadFailed => 'Failed to load group members';

  @override
  String get callerCardTitle => 'You\'re the caller today';

  @override
  String callerCardSubtitle(String group, String time) {
    return '$group · $time';
  }

  @override
  String get callerCardMessageLabel => 'Message to share';

  @override
  String get callerNoReadingToday => 'No reading scheduled today';

  @override
  String callerShareMessage(
      String group, String reading, String time, String link) {
    return 'Today $group is reading $reading. Our call is at $time. Open Bible Read: $link';
  }

  @override
  String callerShareMessageNoReading(String group, String time, String link) {
    return '$group\'s call is at $time. Open Bible Read: $link';
  }

  @override
  String get callerCardCopy => 'Copy text';

  @override
  String get callerCardShare => 'Share';

  @override
  String get callerCardCalendar => 'Add to calendar';

  @override
  String get callerCardCopied => 'Text copied';

  @override
  String get callerCardShareFailed => 'Could not open sharing';

  @override
  String get callerCardCalendarFailed => 'Could not open calendar';

  @override
  String callerCalendarTitle(String group) {
    return '$group Bible reading call';
  }

  @override
  String callerCalendarDetails(String reading) {
    return 'Reading: $reading';
  }

  @override
  String get callerCheckInTitle => 'Who was on the call?';

  @override
  String get callerCheckInSubtitle =>
      'Mark today\'s Reading for people who agreed to caller check-in. They can undo it.';

  @override
  String get callerCheckInMarked => 'Already marked';

  @override
  String get callerCheckInAction => 'Mark reading';

  @override
  String callerCheckInSubmit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mark reading for $count people',
      one: 'Mark reading for 1 person',
    );
    return '$_temp0';
  }

  @override
  String callerCheckInDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Reading marked for $count people',
      one: 'Reading marked for 1 person',
    );
    return '$_temp0';
  }

  @override
  String get callerCheckInFailed =>
      'Could not mark today\'s Reading. Try again.';

  @override
  String get groupMembersCallerCheckInTitle => 'Caller check-in';

  @override
  String get groupMembersCallerCheckInSubtitle =>
      'Let your Group\'s caller mark today\'s Reading for you after the call. You can undo it anytime.';

  @override
  String get groupMembersCallerCheckInFailed =>
      'Could not update caller check-in. Try again.';

  @override
  String get settingsCatchUpReminders => 'Catch-up reminders';

  @override
  String get settingsPrivacySection => 'Privacy & support';

  @override
  String get settingsPrivacySubtitle =>
      'How we collect, use, and protect your data';

  @override
  String get settingsTermsSubtitle => 'Rules for using Bible Read';

  @override
  String get settingsPrivacyChoices => 'Your privacy choices';

  @override
  String get settingsPrivacyChoicesSubtitle =>
      'Access, correct, or delete your personal data';

  @override
  String get settingsSupport => 'Support';

  @override
  String get settingsSupportSubtitle => 'FAQs and contact';

  @override
  String get settingsAccountSection => 'Account';

  @override
  String get settingsDeleteAccount => 'Delete account';

  @override
  String get settingsDeleteAccountSubtitle =>
      'Permanently remove your account and all reading data';

  @override
  String get readThroughModelScopeOldTestament => 'Old Testament';

  @override
  String get readThroughModelScopeNewTestament => 'New Testament';

  @override
  String get readThroughModelScopeWholeBible => 'Whole Bible';

  @override
  String readThroughModelMonthName(String month) {
    String _temp0 = intl.Intl.selectLogic(
      month,
      {
        'm1': 'January',
        'm2': 'February',
        'm3': 'March',
        'm4': 'April',
        'm5': 'May',
        'm6': 'June',
        'm7': 'July',
        'm8': 'August',
        'm9': 'September',
        'm10': 'October',
        'm11': 'November',
        'm12': 'December',
        'other': '?',
      },
    );
    return '$_temp0';
  }

  @override
  String readThroughModelDateMonth(String month, String year) {
    return '$month $year';
  }

  @override
  String readThroughModelDateDay(String day, String month, String year) {
    return '$day $month $year';
  }

  @override
  String readThroughModelOrdinal(String suffix, int n) {
    String _temp0 = intl.Intl.selectLogic(
      suffix,
      {
        'st': '${n}st',
        'nd': '${n}nd',
        'rd': '${n}rd',
        'other': '${n}th',
      },
    );
    return '$_temp0';
  }

  @override
  String readThroughModelOrdinalTime(String ordinal) {
    return '$ordinal time';
  }

  @override
  String milestoneAnnouncerHeadline(String scope) {
    String _temp0 = intl.Intl.selectLogic(
      scope,
      {
        'ot': 'Finished the Old Testament',
        'nt': 'Finished the New Testament',
        'other': 'Finished the Whole Bible',
      },
    );
    return '$_temp0';
  }

  @override
  String milestoneAnnouncerTimesThrough(String ordinal) {
    return '$ordinal time through';
  }

  @override
  String milestoneAnnouncerDetailWithBible(String times, String ordinal) {
    return '$times · and a $ordinal whole Bible';
  }

  @override
  String get reminderServiceNotificationTitle => 'Daily Reminder';

  @override
  String get reminderServiceNotificationBody => 'Time to read your Bible!';

  @override
  String get reminderServiceChannelName => 'Daily Reminder';

  @override
  String get reminderServiceChannelDescription =>
      'Daily reminder to read the Bible';

  @override
  String get habitLifecycleSaveChoiceFailed =>
      'Couldn\'t save your choice. We\'ll ask again next time.';

  @override
  String get habitLifecycleShowUpFailed =>
      'Saved your reading, but couldn\'t mark you as showing up today.';

  @override
  String get feedServiceYou => 'You';

  @override
  String get feedServiceSomeone => 'Someone';

  @override
  String communityFeedReadMe(String reading) {
    return 'You read $reading';
  }

  @override
  String get communityFeedShowedUpMe => 'You showed up';

  @override
  String get communityFeedFinishedOldTestamentMe =>
      'You finished the Old Testament';

  @override
  String get communityFeedFinishedNewTestamentMe =>
      'You finished the New Testament';

  @override
  String get communityFeedFinishedWholeBibleMe =>
      'You finished the Whole Bible';

  @override
  String get groupStreakLabel => 'Group streak';

  @override
  String groupStreakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days together',
      one: '1 day together',
    );
    return '$_temp0';
  }

  @override
  String get groupStreakStart => 'Show up together to start a streak';

  @override
  String get noticeAtCollectionTitle => 'Notice at Collection: ';

  @override
  String get noticeAtCollectionBody =>
      'We collect your reading activity and diagnostic data to run the app. If you sign in with Google, Apple, or email, we also receive your name, email, and profile photo. We do not sell your personal information. ';

  @override
  String get noticeAtCollectionBriefBody =>
      'We collect your reading activity and diagnostic data to run the app, plus your name, email, and photo if you sign in. We don\'t sell your personal information. ';

  @override
  String get createPlanDescriptionSequential =>
      'Read the Bible sequentially from Genesis to Revelation.';

  @override
  String get createPlanDescriptionPortions =>
      'Read portions of the Old and New Testaments daily.';

  @override
  String get createPlanDescriptionThreeOldOneNew =>
      'A balanced schedule: 3 OT chapters (6 days/week) and 1 NT chapter (5 days/week).';

  @override
  String get createPlanDescriptionOldTestament => 'Complete the Old Testament.';

  @override
  String get createPlanDescriptionNewTestament => 'Complete the New Testament.';

  @override
  String get webPhotoLabel => 'An open Bible on a wooden sill in morning light';

  @override
  String get webLandingSectionTitle => 'A small thing, every day, with others';

  @override
  String get webLandingReadTitle => 'Say you read today';

  @override
  String get webLandingReadBody =>
      'One press. Your days shown up only ever go up, even after a week away.';

  @override
  String get webLandingGroupTitle => 'Read with your group';

  @override
  String get webLandingGroupBody =>
      'See who has read, and answer with an Amen.';

  @override
  String get webLandingNameElias => 'Elias';

  @override
  String get webLandingNameNaomi => 'Naomi';

  @override
  String get webLandingNameRuth => 'Ruth';

  @override
  String get webLandingBehindTitle => 'Fall behind, and come back';

  @override
  String get webLandingBehindBody =>
      'Catch up when you can, or adjust the pace of your plan.';

  @override
  String get webLandingPlanName => 'Bible in a Year';

  @override
  String get webLandingProgress => '211 of 260 readings';

  @override
  String get webLandingStartTitle => 'Start with today';

  @override
  String get webLandingCodeBody =>
      'Were you given a group code? Create an account first, then enter it under Circle.';

  @override
  String get webContinueWithApple => 'Continue with Apple';

  @override
  String get webOrUseEmail => 'or use your email';

  @override
  String get webPasswordHint => 'At least 6 characters';

  @override
  String get webShow => 'Show';

  @override
  String get webHide => 'Hide';

  @override
  String get webStartWithoutAccount => 'Start without an account';

  @override
  String get webLanguage => 'Language';

  @override
  String get webLanguageBrowser => 'Browser\'s language';

  @override
  String get webLanguageEnglish => 'English';

  @override
  String get webLanguageSpanish => 'Español';

  @override
  String get webAmensBody => 'When someone says Amen to your reading';

  @override
  String get webNudgesBody => 'When someone in your circle says hello';

  @override
  String get webCallerBody => 'On the mornings you lead the group’s call';

  @override
  String get webDeleteReading => 'Delete reading data';

  @override
  String get webDeleteReadingSubtitle =>
      'Permanently remove your reading on this browser';

  @override
  String get webDeleteReadingTitle => 'Delete your reading?';

  @override
  String get webDeleteReadingBody =>
      'This permanently deletes the reading and streak saved for this guest. It cannot be undone.';

  @override
  String get webDeleteReadingConfirm => 'Delete reading';

  @override
  String get webStartTitle => 'Good places to begin';

  @override
  String get webStartWholeBible => 'The whole Bible';

  @override
  String get webStartWholeBibleDetail => '1,189 chapters, about a year';

  @override
  String get webStartNewTestamentDetail => '260 chapters, about 3 months';

  @override
  String get webStartGospels => 'The Gospels';

  @override
  String get webStartGospelsDetail => '89 chapters, about a month';

  @override
  String get webStartPsalms => 'Psalms';

  @override
  String get webStartPsalmsDetail => '150 psalms, about 2 months';

  @override
  String get webOpenLibrary => 'Open the Library';

  @override
  String get webBookRead => 'Read';

  @override
  String get webBookReading => 'Reading';

  @override
  String get webBookNotYet => 'Not yet';

  @override
  String get webClose => 'Close';

  @override
  String get webViewSchedule => 'View schedule';

  @override
  String webLibraryFirstTime(int done) {
    return '$done of 66 books read so far.';
  }

  @override
  String webLibraryProgress(int times, int done) {
    String _temp0 = intl.Intl.pluralLogic(
      times,
      locale: localeName,
      other: '$times times',
      one: 'once',
    );
    return 'You’ve been all the way through $_temp0. This time, $done of 66 books so far.';
  }

  @override
  String get webLibraryReadThisTime => 'Read this time';

  @override
  String get webLibraryReadingNow => 'Reading now';

  @override
  String get webLibraryReadBefore => 'Read before';

  @override
  String webCountOf(int done, int total) {
    return '$done of $total';
  }

  @override
  String get webLibraryEpistles => 'Epistles and Revelation';

  @override
  String get webPlanYours => 'Your plan';

  @override
  String get webPlanYourGroup => 'Your group';

  @override
  String get webPlanShowMoreDays => 'Show more days';

  @override
  String get webPlanChooseBook => 'Choose at least one book to see your days.';

  @override
  String get webPaceWhatChanges => 'What changes';

  @override
  String get webPaceNow => 'Now';

  @override
  String get webPaceNew => 'New';

  @override
  String get webPaceLastDay => 'Last day';

  @override
  String get webPaceReadingsBehind => 'Readings behind';

  @override
  String webPaceUpTo(int count) {
    return 'Up to $count';
  }

  @override
  String webPaceEnds(String date) {
    return 'Ends $date';
  }

  @override
  String webPaceKept(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count readings you’ve finished stay read.',
      one: 'The reading you’ve finished stays read.',
    );
    return '$_temp0';
  }

  @override
  String get webPaceNextDays => 'Your next days';

  @override
  String get webPaceUse => 'Use this pace';

  @override
  String get webScheduleBehindHint => 'Any order, no rush.';

  @override
  String get webScheduleMarkRead => 'Mark read';

  @override
  String get webScheduleEarlierMonth => 'Earlier month';

  @override
  String get webScheduleLaterMonth => 'Later month';

  @override
  String get webScheduleToRevisit => 'To revisit';

  @override
  String get webScheduleTodayRead => 'Today, read';

  @override
  String webScheduleDates(String start, String end) {
    return '$start – $end';
  }

  @override
  String webGroupPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String webGroupTodayDate(String date) {
    return '$date · Today';
  }

  @override
  String get webGroupCodeLabel => 'Group code';

  @override
  String get webGroupCodeNote =>
      'Six letters and numbers. You can paste the whole invite link too.';

  @override
  String get webJoinSeenBy =>
      'People in this group will see your name and the days you read.';

  @override
  String get webGoToCircle => 'Go to Circle';

  @override
  String get webNoCode => 'No code?';

  @override
  String get webFindGroupDetail => 'Browse groups open to anyone';

  @override
  String get webCreateGroupDetail => 'Start a plan to read together';

  @override
  String get webEnterCodeDetail => 'Someone shared one with you';

  @override
  String get webLookingForGroup => 'Looking for a group?';

  @override
  String get webInviteAnyone => 'Anyone with this code can join.';

  @override
  String get webCopyInviteLink => 'Copy invite link';

  @override
  String get webInviteLinkCopied => 'Link copied';

  @override
  String get webNewCode => 'Get a new code';

  @override
  String webCodeSemantics(String code) {
    return 'Code: $code';
  }

  @override
  String get webFindGroupIntro =>
      'Join an open group to read together. People in it will see your name and the days you read.';

  @override
  String get webHaveCodeInstead => 'Have a code instead?';

  @override
  String get webEmptyCircleBody =>
      'Your Circle is everyone you share a group with. Join one, or start your own and invite people.';

  @override
  String get webEmptyCodeDetail => 'Enter the code or link a friend sent you.';

  @override
  String get webEmptyCreateDetail =>
      'Choose a reading, then invite people to it.';

  @override
  String get webCircleToday => 'Your circle today';

  @override
  String get webGroupLeaveDetail => 'The group carries on for everyone else';

  @override
  String get webGroupDeleteDetail => 'Ends the group for every member';

  @override
  String get webInviteTitle => 'You’re invited to read together';

  @override
  String get webInviteBody =>
      'Create an account and we’ll take you straight to the group.';

  @override
  String get webInviteYourCode => 'Your group code';

  @override
  String get webInviteOpenApp => 'Open in the app';

  @override
  String webCallerSemantics(String day) {
    return '$day, caller';
  }

  @override
  String webCallTimeSemantics(String day) {
    return '$day, call time';
  }

  @override
  String get webFindGroupSearch => 'Search groups';

  @override
  String get webFindGroupNoMatch =>
      'No groups match that. Try another name, or create your own.';

  @override
  String get webNudgeSent => 'Nudge sent';

  @override
  String get webTodayBehindSubtitle => 'Any order, no rush';

  @override
  String get webTodayShownUp => 'You’ve shown up today';

  @override
  String get webTodayRead => 'Read';

  @override
  String get webTodayThisWeek => 'This week';

  @override
  String get webTodayNothingThisWeek => 'Nothing planned this week';

  @override
  String webTodayReaders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count read today',
      one: '1 read today',
      zero: 'No one has read yet today',
    );
    return '$_temp0';
  }

  @override
  String webTodayReadersMore(String names, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$names & $count others',
      one: '$names & 1 other',
    );
    return '$_temp0';
  }

  @override
  String webTodayTwoReaders(String first, String second) {
    return '$first and $second';
  }

  @override
  String get webTodayYou => 'You';

  @override
  String get webTodayRestDay => 'Nothing planned today.';

  @override
  String webTodayRestNextTomorrow(String reading) {
    return 'Nothing planned today. Next is $reading, tomorrow.';
  }

  @override
  String webTodayRestNextOn(String reading, String date) {
    return 'Nothing planned today. Next is $reading, $date.';
  }

  @override
  String webTodayNextTomorrow(String reading) {
    return 'Next is $reading, tomorrow';
  }

  @override
  String webTodayNextOn(String reading, String date) {
    return 'Next is $reading, $date';
  }

  @override
  String get webTodayShowUp => 'Show up today';

  @override
  String get webTodayFinishAtYourPace => 'Finish at your pace';

  @override
  String webTodayEndedBody(int remaining, int total, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other:
          '$remaining readings left of $total. The window closed on $date, but it stays here until you finish. No rush.',
      one:
          '1 reading left of $total. The window closed on $date, but it stays here until you finish. No rush.',
    );
    return '$_temp0';
  }

  @override
  String get webTodayReadingsLeft => 'Readings left';

  @override
  String webTodayFromDate(String date) {
    return 'From $date';
  }

  @override
  String get webTodayNextPlan => 'Start your next plan';

  @override
  String get webTodayNextPlanSubtitle => 'Keep going once this one is done';

  @override
  String get webTodayYourReading => 'Your reading';

  @override
  String get webTodayFirstPlan => 'Your first plan';

  @override
  String get webTodayFirstPlanBody =>
      'Optional: a gentle rhythm to read by, on your own or together.';

  @override
  String get webTodayChooseReading => 'Choose what to read';

  @override
  String get webTodayGoodPlaces => 'Good places to begin';

  @override
  String get webTodayWholeBible => 'The whole Bible';

  @override
  String get webTodayWholeBibleSubtitle => '1,189 chapters, about a year';

  @override
  String get webTodayNewTestamentSubtitle => '260 chapters, about 3 months';

  @override
  String get webTodayGospels => 'The Gospels';

  @override
  String get webTodayGospelsSubtitle => '89 chapters, about a month';

  @override
  String get webTodayPsalmsSubtitle => '150 psalms, about 2 months';

  @override
  String get webTodayShowUpSubtitle => 'Any reading counts, plan or not';

  @override
  String get webTodayFindGroupSubtitle => 'Join an open group to read together';

  @override
  String get webTodayHaveCodeSubtitle => 'Enter one a friend sent you';

  @override
  String get webSyncBody =>
      'When you finish a reading from a plan, should it also count as showing up for the day? Your daily habit can stand on its own. This just saves you the second tap.';

  @override
  String get webSyncSettingsHint => 'You can change this anytime in Settings.';

  @override
  String get webCheckInTearHint => 'Tear off today’s page.';

  @override
  String get webCheckInTearLabel => 'I read today';

  @override
  String get webCheckInIRead => 'I read';

  @override
  String webCheckInReaders(int others, String words) {
    String _temp0 = intl.Intl.pluralLogic(
      others,
      locale: localeName,
      other: 'You and $words others read today.',
      one: 'You and one other read today.',
      zero: 'You read today.',
    );
    return '$_temp0';
  }

  @override
  String webCheckInCount(String key, int count) {
    String _temp0 = intl.Intl.selectLogic(
      key,
      {
        'n2': 'two',
        'n3': 'three',
        'n4': 'four',
        'n5': 'five',
        'n6': 'six',
        'n7': 'seven',
        'n8': 'eight',
        'n9': 'nine',
        'n10': 'ten',
        'other': '$count',
      },
    );
    return '$_temp0';
  }

  @override
  String get webCheckInNotYet => 'Not yet';

  @override
  String webCheckInDayShownUp(String date) {
    return '$date, shown up';
  }

  @override
  String webCheckInDayToday(String date) {
    return '$date, today';
  }

  @override
  String webFinishedLap(String scope, int lap) {
    return '$scope, lap $lap';
  }

  @override
  String webFinishedOn(String date) {
    return 'Finished $date.';
  }

  @override
  String webFinishedBooks(String testament) {
    String _temp0 = intl.Intl.selectLogic(
      testament,
      {
        'old': 'All 39 Old Testament books read',
        'other': 'All 27 New Testament books read',
      },
    );
    return '$_temp0';
  }
}
