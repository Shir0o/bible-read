import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es')
  ];

  /// App title shown by the OS task switcher.
  ///
  /// In en, this message translates to:
  /// **'Bible Reading Challenge'**
  String get appTitle;

  /// Eyebrow above a plan day row.
  ///
  /// In en, this message translates to:
  /// **'DAY {day}'**
  String planDayListDayLabel(int day);

  /// Tag on a day whose chapter count the reader set by hand.
  ///
  /// In en, this message translates to:
  /// **'SET'**
  String get planDayListSetTag;

  /// Accessibility label for a day row decrement button.
  ///
  /// In en, this message translates to:
  /// **'One chapter fewer on day {day}'**
  String planDayListFewerOnDay(int day);

  /// Accessibility label for a day row increment button.
  ///
  /// In en, this message translates to:
  /// **'One chapter more on day {day}'**
  String planDayListMoreOnDay(int day);

  /// Tooltip for editing a schedule day.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get scheduleItemTileEdit;

  /// Tooltip for deleting a schedule day.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get scheduleItemTileDelete;

  /// Title of the dialog confirming a group Reschedule.
  ///
  /// In en, this message translates to:
  /// **'Reschedule for everyone?'**
  String get rebuildConfirmTitle;

  /// Reschedule dialog lead-in. start is a reading reference, finish a short date.
  ///
  /// In en, this message translates to:
  /// **'The plan picks up at {start}, with {days, plural, =1{1 reading day} other{{days} reading days}} left, finishing {finish}.'**
  String rebuildConfirmLeadInFinishing(String start, int days, String finish);

  /// Who a Reschedule affects.
  ///
  /// In en, this message translates to:
  /// **'This changes the dates for everyone in the group.'**
  String get rebuildConfirmEveryone;

  /// Reschedule confirmation: reassurance when the owner has read nothing yet, so there is no example chapter.
  ///
  /// In en, this message translates to:
  /// **'Chapters already read stay marked.'**
  String get rebuildConfirmMarksKept;

  /// Reschedule confirmation: reassurance that every member's read chapters stay marked, with one the owner has read.
  ///
  /// In en, this message translates to:
  /// **'Chapters already read stay marked, like {example}.'**
  String rebuildConfirmMarksKeptLike(String example);

  /// Cancel button.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get rebuildConfirmCancel;

  /// Confirm button that applies the Reschedule.
  ///
  /// In en, this message translates to:
  /// **'Reschedule'**
  String get rebuildConfirmAccept;

  /// One book losing chapters from the plan.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 chapter of {book} leaves the plan.} other{{count} chapters of {book} leave the plan.}}'**
  String rebuildConfirmOneBookLeaving(int count, String book);

  /// List item: chapters of one book leaving the plan.
  ///
  /// In en, this message translates to:
  /// **'{count} of {book}'**
  String rebuildConfirmBookChapters(int count, String book);

  /// Several books losing chapters; items is a comma-separated list.
  ///
  /// In en, this message translates to:
  /// **'{items} and {last} leave the plan.'**
  String rebuildConfirmBooksLeaving(String items, String last);

  /// Pace text when a plan has a single reading.
  ///
  /// In en, this message translates to:
  /// **'1 reading'**
  String get schedulePreviewOneReading;

  /// Number of readings in a plan.
  ///
  /// In en, this message translates to:
  /// **'{count} readings'**
  String schedulePreviewReadingCount(int count);

  /// Estimated pace.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{~1 reading/week} other{~{count} readings/week}}'**
  String schedulePreviewPerWeek(int count);

  /// Readings hidden above the preview window.
  ///
  /// In en, this message translates to:
  /// **'{count} earlier'**
  String schedulePreviewEarlierHidden(int count);

  /// Readings hidden below the preview window.
  ///
  /// In en, this message translates to:
  /// **'{count} more'**
  String schedulePreviewLaterHidden(int count);

  /// Button opening the full schedule.
  ///
  /// In en, this message translates to:
  /// **'View full schedule'**
  String get schedulePreviewViewFull;

  /// Status when caught up.
  ///
  /// In en, this message translates to:
  /// **'On track'**
  String get schedulePreviewOnTrack;

  /// Missed readings, gently worded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reading to revisit} other{{count} readings to revisit}}'**
  String schedulePreviewToRevisit(int count);

  /// Preview header: reading count and pace.
  ///
  /// In en, this message translates to:
  /// **'{count} readings · {pace}'**
  String schedulePreviewSummary(int count, String pace);

  /// Date range of the plan, e.g. Sep 1 – Dec 31, 2026.
  ///
  /// In en, this message translates to:
  /// **'{start} – {end}, {year}'**
  String schedulePreviewDateRange(String start, String end, String year);

  /// Pace for weekly plans.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reading each week} other{{count} readings each week}}'**
  String scheduleViewPaceWeekly(int count);

  /// Pace for daily plans.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reading a day} other{{count} readings a day}}'**
  String scheduleViewPaceDaily(int count);

  /// Label for the current reading when it is today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get scheduleViewToday;

  /// Label for the current reading in weekly plans.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get scheduleViewThisWeek;

  /// Label for the current reading.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get scheduleViewCurrent;

  /// Button scrolling to today's reading.
  ///
  /// In en, this message translates to:
  /// **'Jump to today'**
  String get scheduleViewJumpToToday;

  /// Button scrolling to the current reading.
  ///
  /// In en, this message translates to:
  /// **'Jump to current'**
  String get scheduleViewJumpToCurrent;

  /// Tooltip of the scroll-to-top button.
  ///
  /// In en, this message translates to:
  /// **'Scroll to top'**
  String get scheduleViewScrollToTop;

  /// Readings done out of total.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} read'**
  String scheduleViewProgress(int done, int total);

  /// Catch-up tray title.
  ///
  /// In en, this message translates to:
  /// **'Catch up at your own pace'**
  String get scheduleViewCatchUpTitle;

  /// Catch-up tray body.
  ///
  /// In en, this message translates to:
  /// **'These are still here whenever you\'re ready — in any order, no rush.'**
  String get scheduleViewCatchUpBody;

  /// Missed readings note.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reading to revisit} other{{count} readings to revisit}}'**
  String scheduleViewToRevisit(int count);

  /// Hint under the missed readings note.
  ///
  /// In en, this message translates to:
  /// **'Tap any day below to mark it read — in any order.'**
  String get scheduleViewCatchUpHint;

  /// Chip scrolling to the first missed reading.
  ///
  /// In en, this message translates to:
  /// **'Jump'**
  String get scheduleViewJump;

  /// Shown when the reader is caught up with the group.
  ///
  /// In en, this message translates to:
  /// **'You\'re in step with your group.'**
  String get scheduleViewInStep;

  /// Heading of the full schedule list.
  ///
  /// In en, this message translates to:
  /// **'Full schedule'**
  String get scheduleViewFullSchedule;

  /// Hint beside the full schedule heading.
  ///
  /// In en, this message translates to:
  /// **'Tap a day to mark it'**
  String get scheduleViewTapToMark;

  /// Empty schedule state.
  ///
  /// In en, this message translates to:
  /// **'Choose books to generate a schedule.'**
  String get scheduleViewEmpty;

  /// Marks a month's readings as read.
  ///
  /// In en, this message translates to:
  /// **'Mark month'**
  String get scheduleViewMarkMonth;

  /// Caption on the current row in a group plan; label is already uppercase.
  ///
  /// In en, this message translates to:
  /// **'{label} · WITH GROUP'**
  String scheduleViewWithGroupCaption(String label);

  /// Caption on a missed row.
  ///
  /// In en, this message translates to:
  /// **'TO REVISIT'**
  String get scheduleViewToRevisitCaption;

  /// Caption on a completed row.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get scheduleViewReadCaption;

  /// Book picker title.
  ///
  /// In en, this message translates to:
  /// **'Choose books'**
  String get bookPickerTitle;

  /// Clears the picked books.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get bookPickerClear;

  /// Tooltip closing the book picker.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get bookPickerClose;

  /// Search field hint.
  ///
  /// In en, this message translates to:
  /// **'Find a book'**
  String get bookPickerSearchHint;

  /// Book category.
  ///
  /// In en, this message translates to:
  /// **'The Law'**
  String get bookPickerSectionLaw;

  /// Book category.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get bookPickerSectionHistory;

  /// Book category.
  ///
  /// In en, this message translates to:
  /// **'Poetry'**
  String get bookPickerSectionPoetry;

  /// Book category.
  ///
  /// In en, this message translates to:
  /// **'Prophets'**
  String get bookPickerSectionProphets;

  /// Book category.
  ///
  /// In en, this message translates to:
  /// **'Gospels and Acts'**
  String get bookPickerSectionGospelsActs;

  /// Book category and quick set.
  ///
  /// In en, this message translates to:
  /// **'Paul\'s letters'**
  String get bookPickerSectionPaulsLetters;

  /// Book category.
  ///
  /// In en, this message translates to:
  /// **'Other letters and Revelation'**
  String get bookPickerSectionOtherLetters;

  /// Quick set of books.
  ///
  /// In en, this message translates to:
  /// **'Old Testament'**
  String get bookPickerSetOldTestament;

  /// Quick set of books.
  ///
  /// In en, this message translates to:
  /// **'New Testament'**
  String get bookPickerSetNewTestament;

  /// Quick set of books.
  ///
  /// In en, this message translates to:
  /// **'Gospels'**
  String get bookPickerSetGospels;

  /// Number of books picked.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book} other{{count} books}}'**
  String bookPickerBookCount(int count);

  /// Number of chapters.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 chapter} other{{count} chapters}}'**
  String bookPickerChapterCount(int count);

  /// Picked books and chapters, e.g. 5 books · 139 chapters.
  ///
  /// In en, this message translates to:
  /// **'{books} · {chapters}'**
  String bookPickerSelectionSummary(String books, String chapters);

  /// Note under the selection summary.
  ///
  /// In en, this message translates to:
  /// **'Read in Bible order'**
  String get bookPickerBibleOrder;

  /// Confirms the picked books.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get bookPickerDone;

  /// Removes a section's books.
  ///
  /// In en, this message translates to:
  /// **'Remove all'**
  String get bookPickerRemoveAll;

  /// Adds a section's books.
  ///
  /// In en, this message translates to:
  /// **'Add all'**
  String get bookPickerAddAll;

  /// Snackbar when the group name is empty.
  ///
  /// In en, this message translates to:
  /// **'Please name your group.'**
  String get createPlanNameGroupPrompt;

  /// Snackbar when the plan title is empty.
  ///
  /// In en, this message translates to:
  /// **'Please enter a plan title.'**
  String get createPlanEnterTitlePrompt;

  /// Snackbar when saving fails.
  ///
  /// In en, this message translates to:
  /// **'Error saving plan: {error}'**
  String createPlanErrorSaving(String error);

  /// Snackbar when creating fails.
  ///
  /// In en, this message translates to:
  /// **'Error creating plan: {error}'**
  String createPlanErrorCreating(String error);

  /// Title of the full schedule sheet.
  ///
  /// In en, this message translates to:
  /// **'Full Schedule'**
  String get createPlanFullScheduleTitle;

  /// Placeholder plan title in the live preview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get createPlanPreviewTitle;

  /// Start date when it is today; date like Sep 1.
  ///
  /// In en, this message translates to:
  /// **'Today, {date}'**
  String createPlanStartToday(String date);

  /// Header when editing a plan.
  ///
  /// In en, this message translates to:
  /// **'Edit plan'**
  String get createPlanEditTitle;

  /// Header when creating a plan.
  ///
  /// In en, this message translates to:
  /// **'New plan'**
  String get createPlanNewTitle;

  /// Form section title.
  ///
  /// In en, this message translates to:
  /// **'Who\'s reading'**
  String get createPlanSectionAudience;

  /// Form section title.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get createPlanSectionName;

  /// Form section title.
  ///
  /// In en, this message translates to:
  /// **'What to read'**
  String get createPlanSectionWhatToRead;

  /// Form section title.
  ///
  /// In en, this message translates to:
  /// **'Pace'**
  String get createPlanSectionPace;

  /// Form section title.
  ///
  /// In en, this message translates to:
  /// **'Day one'**
  String get createPlanSectionDayOne;

  /// Submit button when editing.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get createPlanSaveChanges;

  /// Submit button for a group plan.
  ///
  /// In en, this message translates to:
  /// **'Start group plan'**
  String get createPlanStartGroupPlan;

  /// Submit button for a solo plan.
  ///
  /// In en, this message translates to:
  /// **'Start plan'**
  String get createPlanStartPlan;

  /// Audience option.
  ///
  /// In en, this message translates to:
  /// **'Just you'**
  String get createPlanJustYou;

  /// Audience option subtitle.
  ///
  /// In en, this message translates to:
  /// **'Your own pace and progress'**
  String get createPlanJustYouSubtitle;

  /// Audience option.
  ///
  /// In en, this message translates to:
  /// **'With a group'**
  String get createPlanWithGroup;

  /// Audience option subtitle.
  ///
  /// In en, this message translates to:
  /// **'One shared schedule for everyone'**
  String get createPlanWithGroupSubtitle;

  /// Note under the group option.
  ///
  /// In en, this message translates to:
  /// **'After you start, you\'ll get a link and code to invite people.'**
  String get createPlanInviteNote;

  /// Name field hint for a group.
  ///
  /// In en, this message translates to:
  /// **'e.g., Thursday morning group'**
  String get createPlanGroupNameHint;

  /// Name field hint for a plan.
  ///
  /// In en, this message translates to:
  /// **'e.g., Daily Walk'**
  String get createPlanTitleHint;

  /// Helper under the group name field.
  ///
  /// In en, this message translates to:
  /// **'Members see this as the group\'s name.'**
  String get createPlanGroupNameHelper;

  /// Reading method.
  ///
  /// In en, this message translates to:
  /// **'In order'**
  String get createPlanInOrder;

  /// Reading method subtitle.
  ///
  /// In en, this message translates to:
  /// **'Genesis to Revelation'**
  String get createPlanInOrderSubtitle;

  /// Reading method.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get createPlanBalanced;

  /// Reading method subtitle.
  ///
  /// In en, this message translates to:
  /// **'Old and New Testament each day'**
  String get createPlanBalancedSubtitle;

  /// Reading method.
  ///
  /// In en, this message translates to:
  /// **'3 in Old, 1 in New'**
  String get createPlanThreeOneNew;

  /// Reading method subtitle.
  ///
  /// In en, this message translates to:
  /// **'A fixed daily distribution'**
  String get createPlanThreeOneNewSubtitle;

  /// Reading method.
  ///
  /// In en, this message translates to:
  /// **'Old Testament'**
  String get createPlanOldTestament;

  /// Reading method subtitle.
  ///
  /// In en, this message translates to:
  /// **'Genesis to Malachi'**
  String get createPlanOldTestamentSubtitle;

  /// Reading method.
  ///
  /// In en, this message translates to:
  /// **'New Testament'**
  String get createPlanNewTestament;

  /// Reading method subtitle.
  ///
  /// In en, this message translates to:
  /// **'Matthew to Revelation'**
  String get createPlanNewTestamentSubtitle;

  /// Reading method.
  ///
  /// In en, this message translates to:
  /// **'Choose books'**
  String get createPlanChooseBooks;

  /// Reading method subtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick exactly what to read'**
  String get createPlanChooseBooksSubtitle;

  /// Number of chosen books.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book} other{{count} books}}'**
  String createPlanBookCount(int count);

  /// Number of chapters scheduled.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 chapter scheduled} other{{count} chapters scheduled}}'**
  String createPlanChaptersScheduled(int count);

  /// Chosen books summary.
  ///
  /// In en, this message translates to:
  /// **'{books} · {chapters}'**
  String createPlanBooksSummary(String books, String chapters);

  /// Reopens the book picker.
  ///
  /// In en, this message translates to:
  /// **'Change books'**
  String get createPlanChangeBooks;

  /// Label above the pace options.
  ///
  /// In en, this message translates to:
  /// **'Pace by'**
  String get createPlanPaceBy;

  /// Pace option and row label.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get createPlanLength;

  /// Pace option.
  ///
  /// In en, this message translates to:
  /// **'Chapters a day'**
  String get createPlanChaptersADay;

  /// Accessibility label.
  ///
  /// In en, this message translates to:
  /// **'One chapter fewer'**
  String get createPlanOneChapterFewer;

  /// Accessibility label.
  ///
  /// In en, this message translates to:
  /// **'One chapter more'**
  String get createPlanOneChapterMore;

  /// Plan length value.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String createPlanLengthDays(int count);

  /// Accessibility label.
  ///
  /// In en, this message translates to:
  /// **'Shorter'**
  String get createPlanShorter;

  /// Accessibility label.
  ///
  /// In en, this message translates to:
  /// **'Longer'**
  String get createPlanLonger;

  /// Note for the 3+1 schedule.
  ///
  /// In en, this message translates to:
  /// **'To complete this schedule in one year, you must read three OT chapters on six days and one NT chapter on five days. Choose another schedule type to specify days.'**
  String get createPlanFixedScheduleNote;

  /// Label above the weekday chips.
  ///
  /// In en, this message translates to:
  /// **'Reading days'**
  String get createPlanReadingDays;

  /// One-letter weekday chip.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get createPlanDayLetterSun;

  /// One-letter weekday chip.
  ///
  /// In en, this message translates to:
  /// **'M'**
  String get createPlanDayLetterMon;

  /// One-letter weekday chip.
  ///
  /// In en, this message translates to:
  /// **'T'**
  String get createPlanDayLetterTue;

  /// One-letter weekday chip.
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get createPlanDayLetterWed;

  /// One-letter weekday chip.
  ///
  /// In en, this message translates to:
  /// **'T'**
  String get createPlanDayLetterThu;

  /// One-letter weekday chip.
  ///
  /// In en, this message translates to:
  /// **'F'**
  String get createPlanDayLetterFri;

  /// One-letter weekday chip.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get createPlanDayLetterSat;

  /// Weekday name for accessibility.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get createPlanDaySunday;

  /// Weekday name for accessibility.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get createPlanDayMonday;

  /// Weekday name for accessibility.
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get createPlanDayTuesday;

  /// Weekday name for accessibility.
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get createPlanDayWednesday;

  /// Weekday name for accessibility.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get createPlanDayThursday;

  /// Weekday name for accessibility.
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get createPlanDayFriday;

  /// Weekday name for accessibility.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get createPlanDaySaturday;

  /// Start date row.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get createPlanStartDate;

  /// Eyebrow over a preview day.
  ///
  /// In en, this message translates to:
  /// **'DAY {day}'**
  String createPlanDayLabel(int day);

  /// Accessibility hint on the preview line.
  ///
  /// In en, this message translates to:
  /// **'View full schedule'**
  String get createPlanViewFullSchedule;

  /// Where the plan lands.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 reading day} other{{days} reading days}} · ends {date}'**
  String createPlanPreviewLine(int days, String date);

  /// Count of streak freezes left.
  ///
  /// In en, this message translates to:
  /// **'Streak freezes left: {count}'**
  String readStatusStreakFreezesLeft(int count);

  /// Tooltip of the info button.
  ///
  /// In en, this message translates to:
  /// **'About streak freezes'**
  String get readStatusAboutStreakFreezes;

  /// Explains streak freezes.
  ///
  /// In en, this message translates to:
  /// **'Each month includes two automatic grace credits to freeze a missed day. Every 15-day streak earns one extra credit.'**
  String get readStatusStreakFreezesInfo;

  /// Closes the streak freeze dialog.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get readStatusOk;

  /// How many plan readings the user is behind.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reading behind} other{{count} readings behind}}'**
  String catchUpReadingsBehind(int count);

  /// Default on-track label.
  ///
  /// In en, this message translates to:
  /// **'You\'re on track'**
  String get catchUpOnTrack;

  /// On-track subtitle.
  ///
  /// In en, this message translates to:
  /// **'View your schedule'**
  String get catchUpViewSchedule;

  /// Behind subtitle.
  ///
  /// In en, this message translates to:
  /// **'Catch up in any order — no rush'**
  String get catchUpBehindSubtitle;

  /// Screen reader label; ordinal is e.g. "2nd".
  ///
  /// In en, this message translates to:
  /// **'You finished the {scope} for the {ordinal} time'**
  String readThroughSemanticsLabel(String scope, String ordinal);

  /// Uppercase eyebrow, scope already uppercased.
  ///
  /// In en, this message translates to:
  /// **'{scope} · LAP {lap}'**
  String readThroughLapEyebrow(String scope, int lap);

  /// Dismisses the celebration.
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get readThroughKeepIt;

  /// Subject of the headline.
  ///
  /// In en, this message translates to:
  /// **'The Old Testament'**
  String get readThroughTheOldTestament;

  /// Subject of the headline.
  ///
  /// In en, this message translates to:
  /// **'The New Testament'**
  String get readThroughTheNewTestament;

  /// Celebration headline for finishing a testament for the lap-th time. lapKey is first…tenth, or other.
  ///
  /// In en, this message translates to:
  /// **'{lapKey, select, first{{what},\nall the way through.} second{{what},\na second time.} third{{what},\na third time.} fourth{{what},\nfor the fourth time.} fifth{{what},\nfor the fifth time.} sixth{{what},\nfor the sixth time.} seventh{{what},\nfor the seventh time.} eighth{{what},\nfor the eighth time.} ninth{{what},\nfor the ninth time.} tenth{{what},\nfor the tenth time.} other{{what},\nfor the {lap}th time.}}'**
  String readThroughHeadline(String what, String lapKey, int lap);

  /// Footer when testaments are even.
  ///
  /// In en, this message translates to:
  /// **'That is one more time through.'**
  String get readThroughOneMoreTime;

  /// How far the other testament is from pairing into whole Bibles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One more {label} and it makes a whole Bible.} other{{count} more times through the {label} and they make whole Bibles.}}'**
  String readThroughSoloFooter(int count, String label);

  /// No description provided for @readThroughScopeOldTestament.
  ///
  /// In en, this message translates to:
  /// **'Old Testament'**
  String get readThroughScopeOldTestament;

  /// No description provided for @readThroughScopeNewTestament.
  ///
  /// In en, this message translates to:
  /// **'New Testament'**
  String get readThroughScopeNewTestament;

  /// No description provided for @readThroughScopeWholeBible.
  ///
  /// In en, this message translates to:
  /// **'Whole Bible'**
  String get readThroughScopeWholeBible;

  /// Ordinal number; suffix is the English suffix chosen in code (st, nd, rd, th or none).
  ///
  /// In en, this message translates to:
  /// **'{suffix, select, st{{n}st} nd{{n}nd} rd{{n}rd} th{{n}th} other{{n}}}'**
  String readThroughOrdinal(int n, String suffix);

  /// Uppercase eyebrow; ordinal already uppercased.
  ///
  /// In en, this message translates to:
  /// **'AND YOUR {ordinal} WHOLE BIBLE'**
  String readThroughWholeBibleEyebrow(String ordinal);

  /// No description provided for @readThroughPairedOff.
  ///
  /// In en, this message translates to:
  /// **'The two testaments have paired off.'**
  String get readThroughPairedOff;

  /// Tally of testaments and whole Bibles read.
  ///
  /// In en, this message translates to:
  /// **'{nt, plural, =1{1 New Testament} other{{nt} New Testaments}}, {ot} Old — that makes {bible, plural, =1{one complete time} other{{bible} complete times}} through.'**
  String readThroughTally(int nt, int ot, int bible);

  /// Title of the read-through card while loading.
  ///
  /// In en, this message translates to:
  /// **'Times through'**
  String get readThroughSkeletonTimesThrough;

  /// No description provided for @nudgePresetThinkingOfYou.
  ///
  /// In en, this message translates to:
  /// **'Thinking of you today — no pressure, just glad you’re in this with us.'**
  String get nudgePresetThinkingOfYou;

  /// No description provided for @nudgePresetSavedYouASeat.
  ///
  /// In en, this message translates to:
  /// **'We saved you a seat at the table. Read along whenever you’re ready.'**
  String get nudgePresetSavedYouASeat;

  /// No description provided for @nudgePresetGentleWave.
  ///
  /// In en, this message translates to:
  /// **'Just a gentle wave hello. The Word keeps — and so do we.'**
  String get nudgePresetGentleWave;

  /// Error when a nudge was already sent today.
  ///
  /// In en, this message translates to:
  /// **'You’ve already nudged {name} today.'**
  String nudgeAlreadySent(String name);

  /// No description provided for @nudgeSendFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t send your nudge. Please try again.'**
  String get nudgeSendFailed;

  /// No description provided for @nudgeSentTo.
  ///
  /// In en, this message translates to:
  /// **'Nudge sent to {name}'**
  String nudgeSentTo(String name);

  /// No description provided for @nudgeSentBody.
  ///
  /// In en, this message translates to:
  /// **'A gentle note just landed. No pressure on them — or you.'**
  String get nudgeSentBody;

  /// No description provided for @nudgeDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get nudgeDone;

  /// No description provided for @nudgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Nudge {name}'**
  String nudgeTitle(String name);

  /// No description provided for @nudgeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send an encouraging hello'**
  String get nudgeSubtitle;

  /// No description provided for @nudgeExplainer.
  ///
  /// In en, this message translates to:
  /// **'A nudge is a soft tap on the shoulder — never a reminder of what they missed.'**
  String get nudgeExplainer;

  /// No description provided for @nudgeSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get nudgeSending;

  /// No description provided for @nudgeSend.
  ///
  /// In en, this message translates to:
  /// **'Send nudge'**
  String get nudgeSend;

  /// Undo toast after marking readings.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Reading marked as read} other{{count} readings marked as read}}'**
  String burstUndoReadingsMarked(int count);

  /// No description provided for @burstUndoUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get burstUndoUndo;

  /// No description provided for @statusRefreshRefreshing.
  ///
  /// In en, this message translates to:
  /// **'Refreshing...'**
  String get statusRefreshRefreshing;

  /// No description provided for @statusRefreshSuccess.
  ///
  /// In en, this message translates to:
  /// **'Refreshed successfully'**
  String get statusRefreshSuccess;

  /// No description provided for @statusRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Refresh failed'**
  String get statusRefreshFailed;

  /// No description provided for @statusRefreshRelease.
  ///
  /// In en, this message translates to:
  /// **'Release to refresh'**
  String get statusRefreshRelease;

  /// No description provided for @statusRefreshPull.
  ///
  /// In en, this message translates to:
  /// **'Pull to refresh'**
  String get statusRefreshPull;

  /// No description provided for @syncSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'You finished today\'s reading'**
  String get syncSheetTitle;

  /// No description provided for @syncSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'One question, just this once'**
  String get syncSheetSubtitle;

  /// No description provided for @syncSheetBody.
  ///
  /// In en, this message translates to:
  /// **'When you finish a reading from a plan, should it also count as showing up for the day? Your daily habit can stand on its own — this just saves you the second tap. (Marking “I read today” on its own never moves a plan.)'**
  String get syncSheetBody;

  /// Names the settings switch; keep in sync with its label.
  ///
  /// In en, this message translates to:
  /// **'You can change this anytime in Settings › Reading counts as showing up.'**
  String get syncSheetSettingsHint;

  /// No description provided for @syncSheetConfirm.
  ///
  /// In en, this message translates to:
  /// **'Yes, count it as showing up'**
  String get syncSheetConfirm;

  /// No description provided for @syncSheetKeepSeparate.
  ///
  /// In en, this message translates to:
  /// **'Keep them separate'**
  String get syncSheetKeepSeparate;

  /// No description provided for @ambientSyncSavedLocallySemantics.
  ///
  /// In en, this message translates to:
  /// **'Changes saved locally, offline'**
  String get ambientSyncSavedLocallySemantics;

  /// No description provided for @ambientSyncAllSyncedSemantics.
  ///
  /// In en, this message translates to:
  /// **'All changes synced'**
  String get ambientSyncAllSyncedSemantics;

  /// No description provided for @ambientSyncSavedLocally.
  ///
  /// In en, this message translates to:
  /// **'Saved locally'**
  String get ambientSyncSavedLocally;

  /// No description provided for @ambientSyncAllSynced.
  ///
  /// In en, this message translates to:
  /// **'All synced'**
  String get ambientSyncAllSynced;

  /// No description provided for @syncingIndicatorSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing...'**
  String get syncingIndicatorSyncing;

  /// No description provided for @checkInTitle.
  ///
  /// In en, this message translates to:
  /// **'Did you read today?'**
  String get checkInTitle;

  /// Label on the big sun button.
  ///
  /// In en, this message translates to:
  /// **'I READ'**
  String get checkInIRead;

  /// Shown under the big number of days the user has shown up.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{days shown up}}'**
  String checkInDaysShownUp(int count);

  /// No description provided for @checkInThankYou.
  ///
  /// In en, this message translates to:
  /// **'Thank you for being here'**
  String get checkInThankYou;

  /// No description provided for @checkInDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get checkInDone;

  /// Screen reader label of the close chevron.
  ///
  /// In en, this message translates to:
  /// **'Dismiss check-in'**
  String get checkInDismiss;

  /// No description provided for @homeUndoDailyReadingFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to undo daily reading. Please try again.'**
  String get homeUndoDailyReadingFailed;

  /// No description provided for @homeMarkReadingFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to mark reading. Please try again.'**
  String get homeMarkReadingFailed;

  /// No description provided for @homeUpdateReadingFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update reading. Please try again.'**
  String get homeUpdateReadingFailed;

  /// No description provided for @homeLikeReadingFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to like reading. Please try again.'**
  String get homeLikeReadingFailed;

  /// No description provided for @homeUnlikeReadingFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to unlike reading. Please try again.'**
  String get homeUnlikeReadingFailed;

  /// Header date, e.g. MONDAY · JANUARY 5; weekday and month are uppercase.
  ///
  /// In en, this message translates to:
  /// **'{weekday} · {month} {day}'**
  String homeDateEyebrow(String weekday, String month, int day);

  /// No description provided for @homeGreetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get homeGreetingMorning;

  /// No description provided for @homeGreetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get homeGreetingAfternoon;

  /// No description provided for @homeGreetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get homeGreetingEvening;

  /// No description provided for @homeUserNotSignedIn.
  ///
  /// In en, this message translates to:
  /// **'User not signed in.'**
  String get homeUserNotSignedIn;

  /// No description provided for @homeTodaysReading.
  ///
  /// In en, this message translates to:
  /// **'Today’s reading'**
  String get homeTodaysReading;

  /// No description provided for @homeSchedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get homeSchedule;

  /// No description provided for @homeInStepWithGroup.
  ///
  /// In en, this message translates to:
  /// **'In step with your group'**
  String get homeInStepWithGroup;

  /// No description provided for @homeOnTrack.
  ///
  /// In en, this message translates to:
  /// **'You\'re on track'**
  String get homeOnTrack;

  /// No description provided for @homeAlsoCountsAsShowingUp.
  ///
  /// In en, this message translates to:
  /// **'Also counts as showing up today'**
  String get homeAlsoCountsAsShowingUp;

  /// No description provided for @homeDoneOfTotalRead.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} read'**
  String homeDoneOfTotalRead(int done, int total);

  /// Shown after marking a reading; reference is e.g. Genesis 1–2.
  ///
  /// In en, this message translates to:
  /// **'Read · {reference}'**
  String homeReadConfirmation(String reference);

  /// No description provided for @homeMarkAsRead.
  ///
  /// In en, this message translates to:
  /// **'Mark as read'**
  String get homeMarkAsRead;

  /// Group name with a together tag.
  ///
  /// In en, this message translates to:
  /// **'{name} · together'**
  String homeTogether(String name);

  /// No description provided for @homeRestDay.
  ///
  /// In en, this message translates to:
  /// **'Rest day'**
  String get homeRestDay;

  /// No description provided for @homeViewSchedule.
  ///
  /// In en, this message translates to:
  /// **'View schedule'**
  String get homeViewSchedule;

  /// Button that marks the group reading.
  ///
  /// In en, this message translates to:
  /// **'Read with your group'**
  String get homeReadWithYourGroupAction;

  /// Confirmation after marking the group reading.
  ///
  /// In en, this message translates to:
  /// **'Read with your group'**
  String get homeReadWithYourGroupDone;

  /// No description provided for @homePlanEndedFinishAtYourPace.
  ///
  /// In en, this message translates to:
  /// **'Plan ended · finish at your pace'**
  String get homePlanEndedFinishAtYourPace;

  /// Short date the plan ended.
  ///
  /// In en, this message translates to:
  /// **'ended {date}'**
  String homeEndedOn(String date);

  /// No description provided for @homeWrapUpBody.
  ///
  /// In en, this message translates to:
  /// **'{remaining, plural, =1{1 reading left of {total}. The window closed, but it stays here until you finish — no rush.} other{{remaining} readings left of {total}. The window closed, but it stays here until you finish — no rush.}}'**
  String homeWrapUpBody(int remaining, int total);

  /// No description provided for @homeKeepReading.
  ///
  /// In en, this message translates to:
  /// **'Keep reading'**
  String get homeKeepReading;

  /// No description provided for @homeAdjustPace.
  ///
  /// In en, this message translates to:
  /// **'Adjust pace'**
  String get homeAdjustPace;

  /// No description provided for @homeMiniStatusWithRef.
  ///
  /// In en, this message translates to:
  /// **'{lead} · {reference}'**
  String homeMiniStatusWithRef(String lead, String reference);

  /// No description provided for @homeMiniStatusToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get homeMiniStatusToday;

  /// No description provided for @homeMiniStatusBehind.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{{count} behind}}'**
  String homeMiniStatusBehind(int count);

  /// No description provided for @homeMiniStatusEnded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Ended · 1 reading left} other{Ended · {count} readings left}}'**
  String homeMiniStatusEnded(int count);

  /// No description provided for @homeMiniStatusOnTrack.
  ///
  /// In en, this message translates to:
  /// **'On track'**
  String get homeMiniStatusOnTrack;

  /// No description provided for @homeStartReadingPlan.
  ///
  /// In en, this message translates to:
  /// **'Start a reading plan'**
  String get homeStartReadingPlan;

  /// No description provided for @homeStartReadingPlanSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Optional — a gentle rhythm to read by, on your own or together.'**
  String get homeStartReadingPlanSubtitle;

  /// No description provided for @homePresenceBeFirst.
  ///
  /// In en, this message translates to:
  /// **'Be the first to read this'**
  String get homePresenceBeFirst;

  /// names is up to two first names joined by a comma; count is how many names.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{{names} read today}}'**
  String homePresenceReadToday(String names, int count);

  /// No description provided for @homePresenceReadTodayWithOthers.
  ///
  /// In en, this message translates to:
  /// **'{others, plural, =1{{names} & 1 other read today} other{{names} & {others} others read today}}'**
  String homePresenceReadTodayWithOthers(String names, int others);

  /// Bible Library page title.
  ///
  /// In en, this message translates to:
  /// **'Bible Library'**
  String get bibleProgressTitle;

  /// Book category heading.
  ///
  /// In en, this message translates to:
  /// **'Pentateuch'**
  String get bibleProgressCategoryPentateuch;

  /// Book category heading.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get bibleProgressCategoryHistory;

  /// Book category heading.
  ///
  /// In en, this message translates to:
  /// **'Poetry'**
  String get bibleProgressCategoryPoetry;

  /// Book category heading.
  ///
  /// In en, this message translates to:
  /// **'Prophecy'**
  String get bibleProgressCategoryProphecy;

  /// Book category heading.
  ///
  /// In en, this message translates to:
  /// **'Gospels & Acts'**
  String get bibleProgressCategoryGospelsActs;

  /// Book category heading.
  ///
  /// In en, this message translates to:
  /// **'Epistles'**
  String get bibleProgressCategoryEpistles;

  /// Footer under the book grid.
  ///
  /// In en, this message translates to:
  /// **'{count} of 66 books this lap.'**
  String bibleProgressBooksThisLap(int count);

  /// Book tile status and legend.
  ///
  /// In en, this message translates to:
  /// **'Read this lap'**
  String get bibleProgressReadThisLap;

  /// Book tile status and legend.
  ///
  /// In en, this message translates to:
  /// **'Read in an earlier lap'**
  String get bibleProgressReadEarlierLap;

  /// Book tile status.
  ///
  /// In en, this message translates to:
  /// **'Not read yet'**
  String get bibleProgressNotReadYet;

  /// Lap banner eyebrow.
  ///
  /// In en, this message translates to:
  /// **'OLD TESTAMENT LAP {oldLap}  ·  NEW TESTAMENT LAP {newLap}'**
  String bibleProgressLapHeader(int oldLap, int newLap);

  /// Lap banner headline: how many times the whole Bible was read.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Working through it} =1{Been all the way through once} other{Been all the way through {count} times}}'**
  String bibleProgressWholeBibleCount(int count);

  /// Under the count of books read this lap.
  ///
  /// In en, this message translates to:
  /// **'of 66 books'**
  String get bibleProgressOf66Books;

  /// Start plan sheet title.
  ///
  /// In en, this message translates to:
  /// **'When would you like to start?'**
  String get planDetailWhenStart;

  /// Start plan option.
  ///
  /// In en, this message translates to:
  /// **'Start Today'**
  String get planDetailStartToday;

  /// Start plan option.
  ///
  /// In en, this message translates to:
  /// **'Start on January 1st'**
  String get planDetailStartJan1;

  /// Start plan option subtitle.
  ///
  /// In en, this message translates to:
  /// **'Catch up or join late'**
  String get planDetailStartJan1Subtitle;

  /// Start plan option.
  ///
  /// In en, this message translates to:
  /// **'Pick a Date'**
  String get planDetailPickDate;

  /// Start plan option subtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a custom start date'**
  String get planDetailPickDateSubtitle;

  /// Cadence label on the group reading card (daily schedule).
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get planDetailCadenceToday;

  /// Cadence label on the group reading card (weekly schedule).
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get planDetailCadenceThisWeek;

  /// Badge on a shared plan.
  ///
  /// In en, this message translates to:
  /// **'Shared plan'**
  String get planDetailSharedPlan;

  /// Shared plan badge caption.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reader on this schedule} other{{count} readers on this schedule}}'**
  String planDetailReadersOnSchedule(int count);

  /// Header button tooltip.
  ///
  /// In en, this message translates to:
  /// **'Adjust pace'**
  String get planDetailAdjustPace;

  /// Error loading the schedule.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String planDetailError(String error);

  /// Empty schedule.
  ///
  /// In en, this message translates to:
  /// **'No schedule available'**
  String get planDetailNoSchedule;

  /// SnackBar.
  ///
  /// In en, this message translates to:
  /// **'Failed to update read status'**
  String get planDetailReadStatusFailed;

  /// SnackBar.
  ///
  /// In en, this message translates to:
  /// **'Failed to update progress. Please try again.'**
  String get planDetailProgressFailed;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Start This Plan'**
  String get planDetailStartThisPlan;

  /// Section header (shown uppercase).
  ///
  /// In en, this message translates to:
  /// **'Full Schedule'**
  String get planDetailFullSchedule;

  /// Plan day label.
  ///
  /// In en, this message translates to:
  /// **'Day {day}'**
  String planDetailDayNumber(int day);

  /// Group reading card eyebrow.
  ///
  /// In en, this message translates to:
  /// **'{cadence} · with your group'**
  String planDetailWithYourGroup(String cadence);

  /// Group reading card when no one has read yet.
  ///
  /// In en, this message translates to:
  /// **'Be the first to read this'**
  String get planDetailBeFirst;

  /// Group reading card: one member has read.
  ///
  /// In en, this message translates to:
  /// **'{name} have read'**
  String planDetailPresenceOne(String name);

  /// Group reading card: two members have read.
  ///
  /// In en, this message translates to:
  /// **'{first}, {second} have read'**
  String planDetailPresenceTwo(String first, String second);

  /// Group reading card: more than two members have read.
  ///
  /// In en, this message translates to:
  /// **'{first}, {second} & {count, plural, =1{1 other} other{{count} others}} have read'**
  String planDetailPresenceMore(String first, String second, int count);

  /// Group reading card button.
  ///
  /// In en, this message translates to:
  /// **'I read this with the group'**
  String get planDetailReadWithGroup;

  /// Group reading card after marking read.
  ///
  /// In en, this message translates to:
  /// **'You read with your group today.'**
  String get planDetailReadWithGroupToday;

  /// Undo action.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get planDetailUndo;

  /// SnackBar when pinning a plan fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update your pin'**
  String get plansHubPinFailed;

  /// Delete personal plan dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete “{title}”?'**
  String plansHubDeletePlanTitle(String title);

  /// Delete personal plan dialog body.
  ///
  /// In en, this message translates to:
  /// **'This removes the plan from your reading list. Chapters you already read stay in your history.'**
  String get plansHubDeletePlanBody;

  /// Dialog button.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get plansHubCancel;

  /// Dialog button.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get plansHubDelete;

  /// Dialog button for leaving a shared plan.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get plansHubLeave;

  /// SnackBar when deleting a plan fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete \"{title}\". Please try again.'**
  String plansHubDeletePlanFailed(String title);

  /// Owner's delete shared plan dialog title.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String plansHubDeleteGroupTitle(String name);

  /// Member's leave shared plan dialog title.
  ///
  /// In en, this message translates to:
  /// **'Leave “{name}”?'**
  String plansHubLeaveGroupTitle(String name);

  /// Owner's delete shared plan dialog body.
  ///
  /// In en, this message translates to:
  /// **'The plan ends for everyone and is removed from their reading list. Chapters already read stay in everyone’s reading history.'**
  String get plansHubDeleteGroupBody;

  /// Member's leave shared plan dialog body.
  ///
  /// In en, this message translates to:
  /// **'The plan carries on for everyone else.'**
  String get plansHubLeaveGroupBody;

  /// SnackBar when deleting a shared plan fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete \"{name}\". Please try again.'**
  String plansHubDeleteGroupFailed(String name);

  /// SnackBar when leaving a shared plan fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to leave \"{name}\". Please try again.'**
  String plansHubLeaveGroupFailed(String name);

  /// Section heading for personal plans.
  ///
  /// In en, this message translates to:
  /// **'On your own'**
  String get plansHubOnYourOwn;

  /// Section heading for shared plans.
  ///
  /// In en, this message translates to:
  /// **'Together'**
  String get plansHubTogether;

  /// Catch-up row label when a personal plan is on track.
  ///
  /// In en, this message translates to:
  /// **'You\'re on track'**
  String get plansHubOnTrack;

  /// Plan card primary button.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get plansHubContinue;

  /// Plan card menu item.
  ///
  /// In en, this message translates to:
  /// **'Adjust pace'**
  String get plansHubAdjustPace;

  /// Plan card menu item.
  ///
  /// In en, this message translates to:
  /// **'Edit plan'**
  String get plansHubEditPlan;

  /// Plan card menu item.
  ///
  /// In en, this message translates to:
  /// **'Delete plan'**
  String get plansHubDeletePlan;

  /// Plan card menu item.
  ///
  /// In en, this message translates to:
  /// **'Leave plan'**
  String get plansHubLeavePlan;

  /// Plan card menu item.
  ///
  /// In en, this message translates to:
  /// **'Members and invites'**
  String get plansHubMembersAndInvites;

  /// Shared plan card subtitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Reading together · 1 member} other{Reading together · {count} members}}'**
  String plansHubReadingTogether(int count);

  /// Catch-up row label when a shared plan is on track.
  ///
  /// In en, this message translates to:
  /// **'In step with your group'**
  String get plansHubInStepWithGroup;

  /// Tag on a plan pinned to Home.
  ///
  /// In en, this message translates to:
  /// **'Primary on Home'**
  String get plansHubPrimaryOnHome;

  /// Plan card progress.
  ///
  /// In en, this message translates to:
  /// **'{percent}% complete'**
  String plansHubPercentComplete(int percent);

  /// Plan card progress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} read'**
  String plansHubDoneOfTotal(int done, int total);

  /// Empty state button.
  ///
  /// In en, this message translates to:
  /// **'Enroll in a new plan'**
  String get plansHubEnroll;

  /// Empty state title.
  ///
  /// In en, this message translates to:
  /// **'No active plans yet'**
  String get plansHubEmptyTitle;

  /// Empty state body.
  ///
  /// In en, this message translates to:
  /// **'Start a plan to give your reading a gentle rhythm.'**
  String get plansHubEmptyBody;

  /// Pin button tooltip.
  ///
  /// In en, this message translates to:
  /// **'Unpin from Home'**
  String get plansHubUnpin;

  /// Pin button tooltip.
  ///
  /// In en, this message translates to:
  /// **'Pin as Home primary'**
  String get plansHubPin;

  /// Overflow menu tooltip.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get plansHubMoreActions;

  /// Plan state badge.
  ///
  /// In en, this message translates to:
  /// **'Due today'**
  String get plansHubDueToday;

  /// Plan state badge.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get plansHubEnded;

  /// Shared plan presence line.
  ///
  /// In en, this message translates to:
  /// **'No one has read yet'**
  String get plansHubNoOneRead;

  /// Shared plan presence: one reader today.
  ///
  /// In en, this message translates to:
  /// **'{name} read'**
  String plansHubPresenceOne(String name);

  /// Shared plan presence: two readers today.
  ///
  /// In en, this message translates to:
  /// **'{first}, {second} read'**
  String plansHubPresenceTwo(String first, String second);

  /// Shared plan presence: more than two readers today.
  ///
  /// In en, this message translates to:
  /// **'{first}, {second} & {count, plural, =1{1 other} other{{count} others}} read'**
  String plansHubPresenceMore(String first, String second, int count);

  /// Consistency calendar title.
  ///
  /// In en, this message translates to:
  /// **'Showing up'**
  String get consistencyCalendarTitle;

  /// Calendar tooltip.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get consistencyCalendarPreviousMonth;

  /// Calendar tooltip.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get consistencyCalendarNextMonth;

  /// Calendar legend and day status: no reading that day.
  ///
  /// In en, this message translates to:
  /// **'Missed'**
  String get consistencyCalendarMissed;

  /// Calendar legend and day status: read that day.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get consistencyCalendarRead;

  /// Screen-reader label for a calendar day.
  ///
  /// In en, this message translates to:
  /// **'{date}, {status}'**
  String consistencyCalendarDayLabel(String date, String status);

  /// Screen-reader label for today's calendar day.
  ///
  /// In en, this message translates to:
  /// **'{label} (Today)'**
  String consistencyCalendarTodayLabel(String label);

  /// Number of days in the consistency card.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String consistencyCardDays(int count);

  /// Consistency card label.
  ///
  /// In en, this message translates to:
  /// **'Current streak'**
  String get consistencyCardCurrentStreak;

  /// Consistency card label; month is the localized month name.
  ///
  /// In en, this message translates to:
  /// **'Shown up in {month}'**
  String consistencyCardShownUpIn(String month);

  /// Read-through card title.
  ///
  /// In en, this message translates to:
  /// **'Times through'**
  String get readThroughCardTitle;

  /// Read-through count label; each word goes on its own line.
  ///
  /// In en, this message translates to:
  /// **'Whole Bible'**
  String get readThroughCardWholeBible;

  /// Read-through count label; each word goes on its own line.
  ///
  /// In en, this message translates to:
  /// **'Old Testament'**
  String get readThroughCardOldTestament;

  /// Read-through count label; each word goes on its own line.
  ///
  /// In en, this message translates to:
  /// **'New Testament'**
  String get readThroughCardNewTestament;

  /// Read-through card empty state.
  ///
  /// In en, this message translates to:
  /// **'Finish a testament and it lands here.'**
  String get readThroughCardEmpty;

  /// Screen-reader label for lap progress bar.
  ///
  /// In en, this message translates to:
  /// **'Current lap {percent} percent'**
  String readThroughCardLapPercent(int percent);

  /// Row that opens the Bible Library.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get readThroughCardLibrary;

  /// Path tab header eyebrow.
  ///
  /// In en, this message translates to:
  /// **'Keep going'**
  String get journeyEyebrow;

  /// Path tab title.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get journeyTitle;

  /// Path tab header action.
  ///
  /// In en, this message translates to:
  /// **'New plan'**
  String get journeyNewPlan;

  /// Path tab section title.
  ///
  /// In en, this message translates to:
  /// **'Consistency'**
  String get journeyConsistencySection;

  /// Path tab section title.
  ///
  /// In en, this message translates to:
  /// **'Read-throughs'**
  String get journeyReadThroughsSection;

  /// Path tab section title.
  ///
  /// In en, this message translates to:
  /// **'Your rhythm'**
  String get journeyRhythmSection;

  /// Rhythm card title; time is already formatted.
  ///
  /// In en, this message translates to:
  /// **'Around {time}'**
  String rhythmUsualTime(String time);

  /// Under the usual reading time.
  ///
  /// In en, this message translates to:
  /// **'Your usual reading time'**
  String get rhythmUsualTimeLabel;

  /// Rhythm card title when no one time stands out.
  ///
  /// In en, this message translates to:
  /// **'Different times of day'**
  String get rhythmVaried;

  /// Under the title when no one time stands out.
  ///
  /// In en, this message translates to:
  /// **'Your readings don’t gather around one hour'**
  String get rhythmVariedLabel;

  /// Shown until enough readings have a time.
  ///
  /// In en, this message translates to:
  /// **'Your usual time will show here after a week of reading.'**
  String get rhythmTimePending;

  /// Rhythm card; the daily reminder as it is set.
  ///
  /// In en, this message translates to:
  /// **'Your reminder comes at {time}.'**
  String rhythmReminderAt(String time);

  /// Rhythm card; the daily reminder just after it was changed there.
  ///
  /// In en, this message translates to:
  /// **'Your reminder now comes at {time}.'**
  String rhythmReminderNow(String time);

  /// Rhythm card; shown when the daily reminder is off.
  ///
  /// In en, this message translates to:
  /// **'Want a reminder just before you usually read?'**
  String get rhythmReminderOffer;

  /// Button that changes the daily reminder time.
  ///
  /// In en, this message translates to:
  /// **'Move it to {time}'**
  String rhythmReminderMove(String time);

  /// Button that turns the daily reminder on.
  ///
  /// In en, this message translates to:
  /// **'Remind me at {time}'**
  String rhythmReminderSet(String time);

  /// The website’s line in place of the reminder button.
  ///
  /// In en, this message translates to:
  /// **'Reminders are set in the phone app. {time} would suit you.'**
  String rhythmReminderWeb(String time);

  /// Rhythm card title.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{About 1 day a week} other{About {count} days a week}}'**
  String rhythmDaysAWeek(int count);

  /// Rhythm card title.
  ///
  /// In en, this message translates to:
  /// **'Almost every day'**
  String get rhythmAlmostEveryDay;

  /// Rhythm card title.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get rhythmEveryDay;

  /// The time the rhythm covers.
  ///
  /// In en, this message translates to:
  /// **'Over the last 8 weeks'**
  String get rhythmLastWeeks;

  /// The time the rhythm covers, for a newer reader.
  ///
  /// In en, this message translates to:
  /// **'Since {date}'**
  String rhythmSince(String date);

  /// The weekday with the most readings.
  ///
  /// In en, this message translates to:
  /// **'You’re steadiest on {day}.'**
  String rhythmSteadiestDay(String day);

  /// The two weekdays with the most readings.
  ///
  /// In en, this message translates to:
  /// **'You’re steadiest on {first} and {second}.'**
  String rhythmSteadiestDays(String first, String second);

  /// Rhythm card title; the month with the most days shown up.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day in {month}} other{{count} days in {month}}}'**
  String rhythmBestMonth(int count, String month);

  /// Under the best month.
  ///
  /// In en, this message translates to:
  /// **'Your personal best month'**
  String get rhythmBestMonthLabel;

  /// Under the best month when it is this month.
  ///
  /// In en, this message translates to:
  /// **'Your personal best month so far'**
  String get rhythmBestMonthSoFar;

  /// Under the best month, with the days shown up this month.
  ///
  /// In en, this message translates to:
  /// **'Your personal best month. {month} so far: {count}.'**
  String rhythmBestMonthWithCurrent(String month, int count);

  /// Rhythm card title during a reader’s first week.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Your rhythm starts here} =1{1 day in} other{{count} days in}}'**
  String rhythmDaysIn(int count);

  /// Under the title during a reader’s first week.
  ///
  /// In en, this message translates to:
  /// **'Your rhythm is taking shape'**
  String get rhythmDaysInLabel;

  /// Preview line when an option moves the finish later.
  ///
  /// In en, this message translates to:
  /// **'Finish moves later'**
  String get adjustPaceFinishMovesLater;

  /// Preview line for the Keep the finish option.
  ///
  /// In en, this message translates to:
  /// **'Finish stays where it is'**
  String get adjustPaceFinishStays;

  /// Preview line for the chapters-per-day option.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 chapter} other{{count} chapters}} a reading day'**
  String adjustPaceChaptersADay(int count);

  /// Preview line for the Begin again option.
  ///
  /// In en, this message translates to:
  /// **'Day one becomes today'**
  String get adjustPaceDayOneToday;

  /// Preview line plus the resulting finish date.
  ///
  /// In en, this message translates to:
  /// **'{base} · ends {date}'**
  String adjustPacePreviewWithEnd(String base, String date);

  /// Effect of the Stretch option.
  ///
  /// In en, this message translates to:
  /// **'Nothing is marked missed — the days you missed stop being scheduled.'**
  String get adjustPaceEffectStretch;

  /// Effect of the Keep the finish option.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 completed day stays read; the rest spread evenly.} other{{count} completed days stay read; the rest spread evenly.}}'**
  String adjustPaceEffectKeepFinish(int count);

  /// Effect of the chapters-per-day option.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 completed day stays read; remaining chapters read at {perDay} a reading day.} other{{count} completed days stay read; remaining chapters read at {perDay} a reading day.}}'**
  String adjustPaceEffectChaptersPerDay(int count, int perDay);

  /// Effect of the Begin again option.
  ///
  /// In en, this message translates to:
  /// **'Your Showing-up record stays. The plan starts over from today.'**
  String get adjustPaceEffectBeginAgain;

  /// Average pace, e.g. 2.5 ch/day.
  ///
  /// In en, this message translates to:
  /// **'{value} ch/day'**
  String adjustPaceChPerDay(String value);

  /// Option title.
  ///
  /// In en, this message translates to:
  /// **'Stretch it out'**
  String get adjustPaceStretchTitle;

  /// Option description.
  ///
  /// In en, this message translates to:
  /// **'Take the pressure off: the {count, plural, =1{reading day} other{{count} reading days}} you are behind move ahead, and the finish moves later.'**
  String adjustPaceStretchBody(int count);

  /// Option title.
  ///
  /// In en, this message translates to:
  /// **'Keep the finish'**
  String get adjustPaceKeepFinishTitle;

  /// Option description.
  ///
  /// In en, this message translates to:
  /// **'Catch up by reading a little more each reading day until the end date.'**
  String get adjustPaceKeepFinishBody;

  /// Option title.
  ///
  /// In en, this message translates to:
  /// **'Set chapters a day'**
  String get adjustPaceChaptersTitle;

  /// Option description.
  ///
  /// In en, this message translates to:
  /// **'Read a set number of chapters each reading day until the plan is complete.'**
  String get adjustPaceChaptersBody;

  /// Option title.
  ///
  /// In en, this message translates to:
  /// **'Begin again'**
  String get adjustPaceBeginAgainTitle;

  /// Option description.
  ///
  /// In en, this message translates to:
  /// **'Start over from today with the same readings.'**
  String get adjustPaceBeginAgainBody;

  /// Page title.
  ///
  /// In en, this message translates to:
  /// **'Adjust pace'**
  String get adjustPaceTitle;

  /// Intro text on the Adjust pace page.
  ///
  /// In en, this message translates to:
  /// **'You are {count, plural, =1{a day} other{{count} days}} behind. Pick how the plan should bend — none of them erase what you have read.'**
  String adjustPaceIntro(int count);

  /// Note on a shared plan.
  ///
  /// In en, this message translates to:
  /// **'This is a shared plan — your change updates the schedule for everyone in the group.'**
  String get adjustPaceSharedNote;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Preview changes'**
  String get adjustPacePreviewChanges;

  /// Stepper tooltip.
  ///
  /// In en, this message translates to:
  /// **'Decrease chapters per day'**
  String get adjustPaceDecrease;

  /// Stepper tooltip.
  ///
  /// In en, this message translates to:
  /// **'Increase chapters per day'**
  String get adjustPaceIncrease;

  /// Stepper value.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 chapter / day} other{{count} chapters / day}}'**
  String adjustPaceChaptersPerDayValue(int count);

  /// Review page title.
  ///
  /// In en, this message translates to:
  /// **'Review adjustment'**
  String get adjustPaceReviewTitle;

  /// Badge on the review page for Begin again.
  ///
  /// In en, this message translates to:
  /// **'Showing-up record kept · Schedule resets'**
  String get adjustPaceRecordKeptReset;

  /// Badge on the review page.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 completed reading kept} other{{count} completed readings kept}}'**
  String adjustPaceReadingsKept(int count);

  /// Schedule preview title.
  ///
  /// In en, this message translates to:
  /// **'Schedule preview'**
  String get adjustPaceSchedulePreview;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get adjustPaceBack;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Confirm & apply'**
  String get adjustPaceConfirm;

  /// Comparison card title.
  ///
  /// In en, this message translates to:
  /// **'Timeline & pace comparison'**
  String get adjustPaceComparisonTitle;

  /// Comparison label.
  ///
  /// In en, this message translates to:
  /// **'Previous pace'**
  String get adjustPacePreviousPace;

  /// Comparison label.
  ///
  /// In en, this message translates to:
  /// **'New pace'**
  String get adjustPaceNewPace;

  /// Comparison label.
  ///
  /// In en, this message translates to:
  /// **'Previous finish'**
  String get adjustPacePreviousFinish;

  /// Comparison label.
  ///
  /// In en, this message translates to:
  /// **'New finish'**
  String get adjustPaceNewFinish;

  /// SnackBar after adjusting a personal plan.
  ///
  /// In en, this message translates to:
  /// **'Pace adjusted for \"{title}\"'**
  String adjustPaceAppliedPersonal(String title);

  /// SnackBar when adjusting pace fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to adjust pace. Please try again.'**
  String get adjustPaceFailed;

  /// SnackBar after rescheduling a group plan.
  ///
  /// In en, this message translates to:
  /// **'Rescheduled group plan'**
  String get adjustPaceRescheduledGroup;

  /// SnackBar after rescheduling a named group plan.
  ///
  /// In en, this message translates to:
  /// **'Rescheduled group plan for \"{name}\"'**
  String adjustPaceRescheduledGroupNamed(String name);

  /// SnackBar when undoing an Amen fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to remove your Amen. Please try again.'**
  String get readLogViewRemoveAmenFailed;

  /// SnackBar after sending an Amen.
  ///
  /// In en, this message translates to:
  /// **'Amen sent'**
  String get readLogViewAmenSent;

  /// SnackBar when sending an Amen fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to send your Amen. Please try again.'**
  String get readLogViewSendAmenFailed;

  /// Error state of today's readers list.
  ///
  /// In en, this message translates to:
  /// **'Unable to load today\'s readers.\nPlease check your connection.'**
  String get readLogViewLoadError;

  /// Signed-out state title.
  ///
  /// In en, this message translates to:
  /// **'Sign in to see who\'s reading today'**
  String get readLogViewSignInTitle;

  /// Signed-out state body.
  ///
  /// In en, this message translates to:
  /// **'Join a group and encourage others.'**
  String get readLogViewSignInBody;

  /// Empty state title.
  ///
  /// In en, this message translates to:
  /// **'Be the first light today'**
  String get readLogViewEmptyTitle;

  /// Empty state body.
  ///
  /// In en, this message translates to:
  /// **'Read your passage and be an encouragement to others.'**
  String get readLogViewEmptyBody;

  /// Group reading summary when no books are set.
  ///
  /// In en, this message translates to:
  /// **'Bible reading plan'**
  String get communityReadingPlanDefault;

  /// Group reading summary with one book.
  ///
  /// In en, this message translates to:
  /// **'Reading {book}'**
  String communityReadingBook(String book);

  /// Group reading summary with several books.
  ///
  /// In en, this message translates to:
  /// **'Reading {book} +{count} more'**
  String communityReadingBookMore(String book, int count);

  /// Circle header eyebrow when no group filter.
  ///
  /// In en, this message translates to:
  /// **'Together'**
  String get communityEyebrow;

  /// Circle tab header title.
  ///
  /// In en, this message translates to:
  /// **'Circle'**
  String get communityTitle;

  /// Circle header action.
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get communityInviteAction;

  /// Filter chip for all groups.
  ///
  /// In en, this message translates to:
  /// **'Everyone'**
  String get communityFilterEveryone;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t remove your Amen. Please try again.'**
  String get communityAmenRemoveError;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send your Amen. Please try again.'**
  String get communityAmenSendError;

  /// Fallback name for a person with no name.
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get communityReaderFallback;

  /// The current user in the status row.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get communityYou;

  /// Status row semantics.
  ///
  /// In en, this message translates to:
  /// **'{name}, shown up today'**
  String communityStatusShownUp(String name);

  /// Status row semantics.
  ///
  /// In en, this message translates to:
  /// **'{name}, not yet today'**
  String communityStatusNotYet(String name);

  /// Status row semantics for a tappable person.
  ///
  /// In en, this message translates to:
  /// **'{name}, not yet today. Nudge'**
  String communityStatusNotYetNudge(String name);

  /// Feed day heading.
  ///
  /// In en, this message translates to:
  /// **'TODAY'**
  String get communityFeedToday;

  /// Feed day heading.
  ///
  /// In en, this message translates to:
  /// **'YESTERDAY'**
  String get communityFeedYesterday;

  /// intl DateFormat pattern for older feed day headings (shown uppercase).
  ///
  /// In en, this message translates to:
  /// **'EEEE, MMM d'**
  String get communityFeedDayFormat;

  /// Feed empty state title.
  ///
  /// In en, this message translates to:
  /// **'No updates yet today'**
  String get communityFeedEmptyTitle;

  /// Feed empty state body.
  ///
  /// In en, this message translates to:
  /// **'When someone in your Circle reads, it shows up here.'**
  String get communityFeedEmptyBody;

  /// End of the seven-day feed.
  ///
  /// In en, this message translates to:
  /// **'That\'s the week'**
  String get communityFeedEnd;

  /// Feed milestone headline.
  ///
  /// In en, this message translates to:
  /// **'{name} finished the Old Testament'**
  String communityFeedFinishedOldTestament(String name);

  /// Feed milestone headline.
  ///
  /// In en, this message translates to:
  /// **'{name} finished the New Testament'**
  String communityFeedFinishedNewTestament(String name);

  /// Feed milestone headline.
  ///
  /// In en, this message translates to:
  /// **'{name} finished the Whole Bible'**
  String communityFeedFinishedWholeBible(String name);

  /// Feed update headline.
  ///
  /// In en, this message translates to:
  /// **'{name} read {reading}'**
  String communityFeedRead(String name, String reading);

  /// Feed update headline with no reading.
  ///
  /// In en, this message translates to:
  /// **'{name} showed up'**
  String communityFeedShowedUp(String name);

  /// The current user inside a grouped feed headline.
  ///
  /// In en, this message translates to:
  /// **'you'**
  String get communityFeedYouLower;

  /// Two names in a grouped update.
  ///
  /// In en, this message translates to:
  /// **'{first} and {second}'**
  String communityFeedNamesTwo(String first, String second);

  /// Three names in a grouped update.
  ///
  /// In en, this message translates to:
  /// **'{first}, {second} and {third}'**
  String communityFeedNamesThree(String first, String second, String third);

  /// Two names and a count of others.
  ///
  /// In en, this message translates to:
  /// **'{first}, {second} and {count} others'**
  String communityFeedNamesMany(String first, String second, int count);

  /// Grouped update headline (past days).
  ///
  /// In en, this message translates to:
  /// **'{who} read'**
  String communityFeedGroupedRead(String who);

  /// Grouped update headline (today).
  ///
  /// In en, this message translates to:
  /// **'{who} read today'**
  String communityFeedGroupedReadToday(String who);

  /// Label above a milestone update.
  ///
  /// In en, this message translates to:
  /// **'MILESTONE'**
  String get communityMilestoneLabel;

  /// Amen reaction button.
  ///
  /// In en, this message translates to:
  /// **'Amen'**
  String get communityAmen;

  /// Amen button semantics with count.
  ///
  /// In en, this message translates to:
  /// **'Amen, {count}'**
  String communityAmenWithCount(int count);

  /// Sheet title.
  ///
  /// In en, this message translates to:
  /// **'Share which group\'s code?'**
  String get communityShareWhichCode;

  /// Invite sheet title.
  ///
  /// In en, this message translates to:
  /// **'Bring people in'**
  String get communityBringPeopleIn;

  /// Invite sheet row.
  ///
  /// In en, this message translates to:
  /// **'Share a code'**
  String get communityShareCode;

  /// Join by code action.
  ///
  /// In en, this message translates to:
  /// **'Have a code?'**
  String get communityHaveCode;

  /// Browse public groups action.
  ///
  /// In en, this message translates to:
  /// **'Find a group'**
  String get communityFindGroup;

  /// Create group action.
  ///
  /// In en, this message translates to:
  /// **'Create a group'**
  String get communityCreateGroup;

  /// Invite sheet section caption.
  ///
  /// In en, this message translates to:
  /// **'YOUR GROUPS'**
  String get communityYourGroups;

  /// Group member count.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 member} other{{count} members}}'**
  String communityMemberCount(int count);

  /// Members page title and section.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get groupMembersTitle;

  /// Invite action.
  ///
  /// In en, this message translates to:
  /// **'Invite people'**
  String get groupMembersInvitePeople;

  /// Error.
  ///
  /// In en, this message translates to:
  /// **'Failed to load members'**
  String get groupMembersLoadFailed;

  /// Roster header.
  ///
  /// In en, this message translates to:
  /// **'Members · {count}'**
  String groupMembersHeaderCount(int count);

  /// How many members read today.
  ///
  /// In en, this message translates to:
  /// **'{count} read today'**
  String groupMembersReadTodayCount(int count);

  /// The current user in the roster.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get groupMembersYou;

  /// Fallback member name; also the plain member role.
  ///
  /// In en, this message translates to:
  /// **'Member'**
  String get groupMembersMemberFallback;

  /// Fallback name inside the manage tooltip.
  ///
  /// In en, this message translates to:
  /// **'member'**
  String get groupMembersMemberLower;

  /// Member read status.
  ///
  /// In en, this message translates to:
  /// **'Read today'**
  String get groupMembersReadToday;

  /// Member read status.
  ///
  /// In en, this message translates to:
  /// **'Not yet today'**
  String get groupMembersNotYetToday;

  /// Tooltip on a member menu.
  ///
  /// In en, this message translates to:
  /// **'Manage {name}'**
  String groupMembersManageTooltip(String name);

  /// Pending invites header.
  ///
  /// In en, this message translates to:
  /// **'Pending · {count}'**
  String groupMembersPendingCount(int count);

  /// Cancel button.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get groupMembersCancel;

  /// Fallback name in the nudge sheet.
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get groupMembersReaderFallback;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t cancel the invite'**
  String get groupMembersCancelInviteError;

  /// Member action.
  ///
  /// In en, this message translates to:
  /// **'Send a nudge'**
  String get groupMembersSendNudge;

  /// Member action.
  ///
  /// In en, this message translates to:
  /// **'Make admin'**
  String get groupMembersMakeAdmin;

  /// Member action.
  ///
  /// In en, this message translates to:
  /// **'Remove admin role'**
  String get groupMembersRemoveAdmin;

  /// Member action.
  ///
  /// In en, this message translates to:
  /// **'Transfer ownership'**
  String get groupMembersTransferOwnership;

  /// Member action.
  ///
  /// In en, this message translates to:
  /// **'Remove from group'**
  String get groupMembersRemoveFromGroup;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Transfer ownership?'**
  String get groupMembersTransferTitle;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'{name} will become the owner and you’ll become an admin. This can’t be undone by you alone.'**
  String groupMembersTransferBody(String name);

  /// Fallback name in dialogs.
  ///
  /// In en, this message translates to:
  /// **'This member'**
  String get groupMembersThisMember;

  /// Dialog confirm.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get groupMembersTransferConfirm;

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Remove member?'**
  String get groupMembersRemoveTitle;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'{name} will be removed from the group.'**
  String groupMembersRemoveBody(String name);

  /// Dialog confirm.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get groupMembersRemoveConfirm;

  /// Checkbox in the remove member dialog.
  ///
  /// In en, this message translates to:
  /// **'Change the join code too'**
  String get groupMembersRemoveChangeCode;

  /// Checkbox detail in the remove member dialog.
  ///
  /// In en, this message translates to:
  /// **'Codes and links you’ve already shared will stop working.'**
  String get groupMembersRemoveChangeCodeDetail;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Member removed, but the join code couldn’t be changed. Try again from Invite people.'**
  String get groupMembersRemoveCodeFailed;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get groupMembersGenericError;

  /// Role label.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get groupMembersRoleOwner;

  /// Role label.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get groupMembersRoleAdmin;

  /// Invite row detail.
  ///
  /// In en, this message translates to:
  /// **'Share a link or code'**
  String get groupMembersShareLinkOrCode;

  /// Settings link.
  ///
  /// In en, this message translates to:
  /// **'Group settings'**
  String get groupMembersGroupSettings;

  /// Settings link detail.
  ///
  /// In en, this message translates to:
  /// **'Name, visibility, reschedule'**
  String get groupMembersGroupSettingsDetail;

  /// Role badge.
  ///
  /// In en, this message translates to:
  /// **'OWNER'**
  String get groupMembersBadgeOwner;

  /// Role badge.
  ///
  /// In en, this message translates to:
  /// **'ADMIN'**
  String get groupMembersBadgeAdmin;

  /// Nudge chip.
  ///
  /// In en, this message translates to:
  /// **'Nudge'**
  String get groupMembersNudge;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Failed to load group settings'**
  String get editGroupLoadFailed;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Please name your group.'**
  String get editGroupNameRequired;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Group settings saved'**
  String get editGroupSaved;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Failed to save group settings'**
  String get editGroupSaveFailed;

  /// Dialog title and button.
  ///
  /// In en, this message translates to:
  /// **'Delete Group'**
  String get editGroupDeleteGroup;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'The group ends for every member and is removed. Chapters already read stay in everyone’s reading history.'**
  String get editGroupDeleteBody;

  /// Dialog cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get editGroupCancel;

  /// Dialog confirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get editGroupDeleteConfirm;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Group deleted'**
  String get editGroupDeleted;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete group'**
  String get editGroupDeleteFailed;

  /// Dialog title and button.
  ///
  /// In en, this message translates to:
  /// **'Leave Group'**
  String get editGroupLeaveGroup;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'You leave this group. The group stays intact for the other members, and your reading record for it is removed.'**
  String get editGroupLeaveBody;

  /// Dialog confirm.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get editGroupLeaveConfirm;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'You left the group'**
  String get editGroupLeft;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Failed to leave group'**
  String get editGroupLeaveFailed;

  /// Page title.
  ///
  /// In en, this message translates to:
  /// **'Group settings'**
  String get editGroupTitle;

  /// Section title.
  ///
  /// In en, this message translates to:
  /// **'Group Settings'**
  String get editGroupSectionSettings;

  /// Text field label.
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get editGroupNameLabel;

  /// Section title.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get editGroupSectionSchedule;

  /// Section title.
  ///
  /// In en, this message translates to:
  /// **'Manage group'**
  String get editGroupSectionManage;

  /// Switch title.
  ///
  /// In en, this message translates to:
  /// **'Public Group'**
  String get editGroupPublicTitle;

  /// Switch detail.
  ///
  /// In en, this message translates to:
  /// **'Visible in group search results'**
  String get editGroupPublicDetail;

  /// Tile title.
  ///
  /// In en, this message translates to:
  /// **'Reschedule'**
  String get editGroupReschedule;

  /// Tile detail.
  ///
  /// In en, this message translates to:
  /// **'Move the dates for every member'**
  String get editGroupRescheduleDetail;

  /// Save button while saving.
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get editGroupSaving;

  /// Save button.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get editGroupSaveChanges;

  /// Error.
  ///
  /// In en, this message translates to:
  /// **'Could not load the code. Check your connection.'**
  String get shareCodeLoadError;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get shareCodeCopied;

  /// Text shared with an invite link.
  ///
  /// In en, this message translates to:
  /// **'Join my group \"{groupName}\" on Bible Reading Challenge: {link}'**
  String shareCodeShareText(String groupName, String link);

  /// Dialog title.
  ///
  /// In en, this message translates to:
  /// **'Regenerate code?'**
  String get shareCodeRegenerateTitle;

  /// Dialog body.
  ///
  /// In en, this message translates to:
  /// **'The current code will stop working. Anyone who has it will no longer be able to use it to join.'**
  String get shareCodeRegenerateBody;

  /// Dialog cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get shareCodeCancel;

  /// Dialog confirm.
  ///
  /// In en, this message translates to:
  /// **'Regenerate'**
  String get shareCodeRegenerateConfirm;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'New code generated — the old one no longer works'**
  String get shareCodeRegenerated;

  /// Snackbar.
  ///
  /// In en, this message translates to:
  /// **'Could not generate a new code. Try again.'**
  String get shareCodeRegenerateFailed;

  /// Page title.
  ///
  /// In en, this message translates to:
  /// **'Share code'**
  String get shareCodeTitle;

  /// Retry button.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get shareCodeTryAgain;

  /// Caption above the code.
  ///
  /// In en, this message translates to:
  /// **'GROUP JOIN CODE'**
  String get shareCodeLabel;

  /// Hint under the code.
  ///
  /// In en, this message translates to:
  /// **'People can enter this code to join {groupName}.'**
  String shareCodeHint(String groupName);

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Share invite link'**
  String get shareCodeShareLink;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get shareCodeCopy;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Regenerate code'**
  String get shareCodeRegenerate;

  /// Note under regenerate.
  ///
  /// In en, this message translates to:
  /// **'The old code stops working.'**
  String get shareCodeOldStops;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get shareCodeDone;

  /// Default page title.
  ///
  /// In en, this message translates to:
  /// **'Enter a code'**
  String get joinByCodeTitle;

  /// Validation error.
  ///
  /// In en, this message translates to:
  /// **'Enter the code that was shared with you.'**
  String get joinByCodeEmpty;

  /// Validation error.
  ///
  /// In en, this message translates to:
  /// **'Group codes are 6 characters.'**
  String get joinByCodeLength;

  /// Lookup error.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find a group with that code. Check it and try again.'**
  String get joinByCodeNotFound;

  /// Error.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get joinByCodeError;

  /// Snackbar after joining.
  ///
  /// In en, this message translates to:
  /// **'You joined {groupName}'**
  String joinByCodeJoined(String groupName);

  /// Text field label.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get joinByCodeFieldLabel;

  /// Text field hint.
  ///
  /// In en, this message translates to:
  /// **'6-character group code'**
  String get joinByCodeFieldHint;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Find'**
  String get joinByCodeFind;

  /// Note on preview.
  ///
  /// In en, this message translates to:
  /// **'You\'re already in this group'**
  String get joinByCodeAlreadyMember;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Join group'**
  String get joinByCodeJoin;

  /// Empty Circle title.
  ///
  /// In en, this message translates to:
  /// **'No one here yet'**
  String get emptyGroupTitle;

  /// Empty Circle body.
  ///
  /// In en, this message translates to:
  /// **'Your Circle is everyone you share a group with.'**
  String get emptyGroupBody;

  /// Find group sheet subtitle.
  ///
  /// In en, this message translates to:
  /// **'Join an open group to read together.'**
  String get emptyGroupFindSubtitle;

  /// Find group sheet empty.
  ///
  /// In en, this message translates to:
  /// **'No public groups available at this time.'**
  String get emptyGroupNoPublic;

  /// Group card.
  ///
  /// In en, this message translates to:
  /// **'No reading today'**
  String get groupCardNoReading;

  /// Today's chapters.
  ///
  /// In en, this message translates to:
  /// **'Reading: {chapters}'**
  String groupCardReading(String chapters);

  /// Group card.
  ///
  /// In en, this message translates to:
  /// **'No Daily Goal'**
  String get groupCardNoDailyGoal;

  /// Daily goal.
  ///
  /// In en, this message translates to:
  /// **'Daily Goal: Read {count, plural, =1{1 Chapter} other{{count} Chapters}}'**
  String groupCardDailyGoal(int count);

  /// Group card semantics.
  ///
  /// In en, this message translates to:
  /// **'Group {name}, {reading}, {percent}% complete'**
  String groupCardSemantics(String name, String reading, int percent);

  /// Caption under percent.
  ///
  /// In en, this message translates to:
  /// **'Group Goal'**
  String get groupCardGroupGoal;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'View schedule'**
  String get groupCardViewSchedule;

  /// Member count.
  ///
  /// In en, this message translates to:
  /// **'{count} Members'**
  String groupMembersListCount(int count);

  /// Empty list.
  ///
  /// In en, this message translates to:
  /// **'No members'**
  String get groupMembersListNoMembers;

  /// Member status.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get groupMembersListNotYet;

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Completed reading for today'**
  String get groupMembersListCompletedTooltip;

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Has not read today'**
  String get groupMembersListNotReadTooltip;

  /// Who said Amen.
  ///
  /// In en, this message translates to:
  /// **'{names} and {count, plural, =1{1 other} other{{count} others}}'**
  String feedCardLikesMore(String names, int count);

  /// Fallback name.
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get profileSummaryReaderFallback;

  /// Affordance.
  ///
  /// In en, this message translates to:
  /// **'View Profile'**
  String get profileSummaryViewProfile;

  /// Shown when the server refuses an action because Firebase App Check could not verify the app.
  ///
  /// In en, this message translates to:
  /// **'Bible Read couldn’t be verified, so this didn’t go through. Check your connection and try again.'**
  String get appCheckErrorMessage;

  /// Tooltip of the menu icon button.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get menuButtonTooltip;

  /// Tooltip of the back chevron in sub-screen headers.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get subHeaderBackTooltip;

  /// Screen reader label of the sun mark once today's reading is done.
  ///
  /// In en, this message translates to:
  /// **'You read today — open check-in'**
  String get sunMarkDoneLabel;

  /// Screen reader label of the sun mark before today's reading.
  ///
  /// In en, this message translates to:
  /// **'Open today’s check-in'**
  String get sunMarkOpenLabel;

  /// Label and tooltip of the avatar that opens the menu.
  ///
  /// In en, this message translates to:
  /// **'Open menu'**
  String get appHeaderOpenMenu;

  /// Menu sheet row that opens settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get appMenuSettings;

  /// Fallback display name when the user has none.
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get appMenuDefaultName;

  /// Streak shown under the name in the menu sheet.
  ///
  /// In en, this message translates to:
  /// **'{count}-day streak'**
  String appMenuStreak(int count);

  /// Encouragement shown when the user has no streak.
  ///
  /// In en, this message translates to:
  /// **'Keep showing up.'**
  String get appMenuKeepShowingUp;

  /// Label of an email field.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get accountEmailLabel;

  /// Label of a password field.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get accountPasswordLabel;

  /// Tooltip to hide a password.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get accountHidePassword;

  /// Tooltip to show a password.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get accountShowPassword;

  /// Snackbar when email sign-in fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to sign in. Please check credentials.'**
  String get loginFormFailed;

  /// Email sign-in form button.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get loginFormSignIn;

  /// Snackbar when sign-up fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to sign up. Please try again.'**
  String get signupFormFailed;

  /// Snackbar when the two passwords differ.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get signupFormPasswordsMismatch;

  /// Label of the confirm password field.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get signupFormConfirmPassword;

  /// Sign-up form button.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get signupFormSignUp;

  /// Snackbar when a sign-in attempt fails.
  ///
  /// In en, this message translates to:
  /// **'Sign in failed. Please try again.'**
  String get accountSignInFailed;

  /// Google sign-in button.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get accountContinueWithGoogle;

  /// Title of the guest account sheet.
  ///
  /// In en, this message translates to:
  /// **'Read alongside others'**
  String get guestSheetTitle;

  /// Body of the guest account sheet.
  ///
  /// In en, this message translates to:
  /// **'Sign in to join groups, build streaks, and read alongside others.'**
  String get guestSheetBody;

  /// Guest sheet button to sign in with email.
  ///
  /// In en, this message translates to:
  /// **'Sign in with email'**
  String get guestSheetSignInWithEmail;

  /// Guest sheet link to sign up with email.
  ///
  /// In en, this message translates to:
  /// **'Create an account with email'**
  String get guestSheetCreateWithEmail;

  /// Reassurance on the guest sheet.
  ///
  /// In en, this message translates to:
  /// **'Your reading history and streak will be preserved.'**
  String get guestSheetPreserved;

  /// First line of the welcome title, including its trailing line break.
  ///
  /// In en, this message translates to:
  /// **'Read Together,\n'**
  String get welcomeTitleLine1;

  /// Second line of the welcome title (accent colour).
  ///
  /// In en, this message translates to:
  /// **'Grow Together'**
  String get welcomeTitleLine2;

  /// Welcome page description.
  ///
  /// In en, this message translates to:
  /// **'Follow a Bible plan with friends and encourage each other every day.'**
  String get welcomeDescription;

  /// Welcome page primary button.
  ///
  /// In en, this message translates to:
  /// **'Start Reading'**
  String get welcomeStartReading;

  /// Welcome page button for returning users.
  ///
  /// In en, this message translates to:
  /// **'I already have an account'**
  String get welcomeHaveAccount;

  /// Welcome page link to sign up.
  ///
  /// In en, this message translates to:
  /// **'Create an account'**
  String get welcomeCreateAccount;

  /// Snackbar when Google sign-in is cancelled or stops before finishing.
  ///
  /// In en, this message translates to:
  /// **'Sign-in didn\'t finish. Please try again.'**
  String get authSelectionCancelled;

  /// Generic sign-in error snackbar.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get accountSomethingWentWrong;

  /// Title of the sign-in choice page.
  ///
  /// In en, this message translates to:
  /// **'Join the Circle'**
  String get authSelectionTitle;

  /// Body of the sign-in choice page.
  ///
  /// In en, this message translates to:
  /// **'Sign up to track your progress and connect with your reading group.'**
  String get authSelectionBody;

  /// Button to sign up with email.
  ///
  /// In en, this message translates to:
  /// **'Sign up with email'**
  String get authSelectionSignUpWithEmail;

  /// Prompt before the log in link (keep the trailing space).
  ///
  /// In en, this message translates to:
  /// **'Already have an account? '**
  String get authSelectionHaveAccount;

  /// Link to the log in page.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get authSelectionLogIn;

  /// Validation message when a field is empty.
  ///
  /// In en, this message translates to:
  /// **'Please fill in all fields'**
  String get loginFillAllFields;

  /// Validation message for a bad email.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address'**
  String get accountInvalidEmail;

  /// Snackbar after a reset email is sent.
  ///
  /// In en, this message translates to:
  /// **'Password reset email sent'**
  String get loginResetSent;

  /// Snackbar when the reset email fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to send reset email. Please try again.'**
  String get loginResetFailed;

  /// Log in page title.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get loginWelcomeBack;

  /// Log in page subtitle.
  ///
  /// In en, this message translates to:
  /// **'Join your circle in daily Scripture reading'**
  String get loginSubtitle;

  /// Tooltip to clear the email field.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get loginClear;

  /// Screen reader label and tooltip of the forgot password link.
  ///
  /// In en, this message translates to:
  /// **'Forgot password'**
  String get loginForgotPasswordLabel;

  /// Forgot password link text.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get loginForgotPassword;

  /// Divider between sign-in options.
  ///
  /// In en, this message translates to:
  /// **'OR'**
  String get loginOr;

  /// Prompt before the sign up link (keep the trailing space).
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? '**
  String get loginNoAccount;

  /// Link to the sign up page.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get loginSignUp;

  /// Title of the password reset dialog.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get loginResetTitle;

  /// Body of the password reset dialog.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address to receive a password reset link.'**
  String get loginResetBody;

  /// Tooltip to clear the email in the reset dialog.
  ///
  /// In en, this message translates to:
  /// **'Clear email'**
  String get loginClearEmail;

  /// Cancel button.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get accountCancel;

  /// Button that sends the reset link.
  ///
  /// In en, this message translates to:
  /// **'Send Link'**
  String get loginSendLink;

  /// Validation message for a short password.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters'**
  String get signupPasswordTooShort;

  /// Sign up page title.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get signupTitle;

  /// Sign up page subtitle.
  ///
  /// In en, this message translates to:
  /// **'Join a group to start reading together.'**
  String get signupSubtitle;

  /// Label of the name field.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get signupFullName;

  /// Tooltip to clear the name field.
  ///
  /// In en, this message translates to:
  /// **'Clear name'**
  String get signupClearName;

  /// Start of the age confirmation and terms sentence shown beside sign-in and sign-up buttons, before the Terms of Service link (keep the trailing space).
  ///
  /// In en, this message translates to:
  /// **'By continuing, you confirm you\'re 13 or older and agree to our '**
  String get signupTermsPrefix;

  /// Terms of Service link.
  ///
  /// In en, this message translates to:
  /// **'Terms of Service'**
  String get signupTermsOfService;

  /// Text between the two legal links (keep the spaces).
  ///
  /// In en, this message translates to:
  /// **' and '**
  String get signupTermsAnd;

  /// Privacy Policy link.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get signupPrivacyPolicy;

  /// End of the terms sentence.
  ///
  /// In en, this message translates to:
  /// **'.'**
  String get signupTermsSuffix;

  /// Sign up page submit button.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get signupCreateAccount;

  /// Divider before social sign-in buttons.
  ///
  /// In en, this message translates to:
  /// **'Or continue with'**
  String get signupOrContinueWith;

  /// Screen reader label of the Google button.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get signupSignInWithGoogle;

  /// Screen reader name of the main navigation in the web and tablet layouts.
  ///
  /// In en, this message translates to:
  /// **'Main'**
  String get shellNavigation;

  /// Screen reader label and tooltip of the account button in the top bar.
  ///
  /// In en, this message translates to:
  /// **'Your account and settings'**
  String get shellAccount;

  /// Bottom navigation tab: Today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get mainNavToday;

  /// Bottom navigation tab: Circle (community).
  ///
  /// In en, this message translates to:
  /// **'Circle'**
  String get mainNavCircle;

  /// Bottom navigation tab: Path (journey).
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get mainNavPath;

  /// Android notification channel name for push messages shown in the foreground.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get mainNotificationChannelName;

  /// Snackbar when saving a preference fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update preference'**
  String get settingsUpdatePreferenceFailed;

  /// Snackbar when saving notification preferences fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update preferences'**
  String get settingsUpdatePreferencesFailed;

  /// Snackbar after the account is deleted.
  ///
  /// In en, this message translates to:
  /// **'Account deleted successfully'**
  String get settingsAccountDeleted;

  /// Snackbar when account deletion fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete account'**
  String get settingsDeleteFailed;

  /// Title of the delete account dialog.
  ///
  /// In en, this message translates to:
  /// **'Delete account?'**
  String get settingsDeleteDialogTitle;

  /// Body of the delete account dialog.
  ///
  /// In en, this message translates to:
  /// **'This action is permanent. It will permanently delete all your reading data, reflections, streaks, and remove you from any reading groups. This cannot be undone.'**
  String get settingsDeleteDialogBody;

  /// Confirm button of the delete account dialog.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get settingsDelete;

  /// Snackbar when deletion needs a recent sign-in.
  ///
  /// In en, this message translates to:
  /// **'Please sign out and sign in again before deleting your account for security.'**
  String get settingsDeleteRequiresRecentLogin;

  /// Settings button to sign in with email.
  ///
  /// In en, this message translates to:
  /// **'Email Sign In'**
  String get settingsEmailSignIn;

  /// Settings button to sign up with email.
  ///
  /// In en, this message translates to:
  /// **'Email Sign Up'**
  String get settingsEmailSignUp;

  /// Display name for a guest user.
  ///
  /// In en, this message translates to:
  /// **'Guest Reader'**
  String get settingsGuestReader;

  /// Display name when the account has none.
  ///
  /// In en, this message translates to:
  /// **'No Name'**
  String get settingsNoName;

  /// Title of the guest backup card.
  ///
  /// In en, this message translates to:
  /// **'Back up your reading'**
  String get settingsBackUpTitle;

  /// Label under the guest backup card title.
  ///
  /// In en, this message translates to:
  /// **'Guest session'**
  String get settingsGuestSession;

  /// Body of the guest backup card.
  ///
  /// In en, this message translates to:
  /// **'Connect an account to preserve your reading streak across devices and read alongside friends.'**
  String get settingsBackUpBody;

  /// Button on the guest backup card.
  ///
  /// In en, this message translates to:
  /// **'Sign in / Link account'**
  String get settingsLinkAccount;

  /// Sign out button.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get settingsSignOut;

  /// Settings section title.
  ///
  /// In en, this message translates to:
  /// **'App settings'**
  String get settingsAppSection;

  /// Title of the auto-mark preference.
  ///
  /// In en, this message translates to:
  /// **'Reading counts as showing up'**
  String get settingsAutoMarkTitle;

  /// Explanation of the auto-mark preference. The quoted text is the home page's daily check-in button.
  ///
  /// In en, this message translates to:
  /// **'When you finish a reading from a plan, it also counts as showing up for the day. Marking \"I read today\" on its own never moves a plan.'**
  String get settingsAutoMarkBody;

  /// Title of the usage-measurement opt-out switch.
  ///
  /// In en, this message translates to:
  /// **'Share usage totals'**
  String get settingsUsageMeasurementTitle;

  /// Explanation of the usage-measurement opt-out switch.
  ///
  /// In en, this message translates to:
  /// **'Sends a daily app-open count so we can measure whether retention changes help. Totals only — never your readings, reflections, or group names.'**
  String get settingsUsageMeasurementBody;

  /// Settings section title.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotificationsSection;

  /// Daily reminder switch title.
  ///
  /// In en, this message translates to:
  /// **'Daily reminder'**
  String get settingsDailyReminder;

  /// Daily reminder subtitle when on; time is already formatted.
  ///
  /// In en, this message translates to:
  /// **'A gentle nudge at {time}'**
  String settingsReminderAt(String time);

  /// Daily reminder subtitle when off.
  ///
  /// In en, this message translates to:
  /// **'Get a gentle nudge to read each day'**
  String get settingsReminderOff;

  /// Row that opens the reminder time picker.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get settingsTime;

  /// Switch for notifications when someone says amen to your reading.
  ///
  /// In en, this message translates to:
  /// **'Amens'**
  String get settingsAmens;

  /// Switch for notifications when someone nudges you.
  ///
  /// In en, this message translates to:
  /// **'Nudges'**
  String get settingsNudges;

  /// Switch for morning reminders when the reader is the day's caller.
  ///
  /// In en, this message translates to:
  /// **'Caller reminders'**
  String get settingsCallerReminders;

  /// Group settings tile opening the weekday caller roster.
  ///
  /// In en, this message translates to:
  /// **'Caller reminders'**
  String get editGroupCallSchedule;

  /// Subtitle for the caller roster tile in Group settings.
  ///
  /// In en, this message translates to:
  /// **'Set a caller and time for each weekday'**
  String get editGroupCallScheduleDetail;

  /// Title of the weekday caller roster page.
  ///
  /// In en, this message translates to:
  /// **'Caller reminders'**
  String get callScheduleTitle;

  /// Explanation at the top of the weekday caller roster page.
  ///
  /// In en, this message translates to:
  /// **'Choose a caller and call time for each weekday. That caller gets a morning reminder and a ready-to-share message on their day.'**
  String get callScheduleIntro;

  /// No description provided for @callScheduleWeekdayMonday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get callScheduleWeekdayMonday;

  /// No description provided for @callScheduleWeekdayTuesday.
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get callScheduleWeekdayTuesday;

  /// No description provided for @callScheduleWeekdayWednesday.
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get callScheduleWeekdayWednesday;

  /// No description provided for @callScheduleWeekdayThursday.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get callScheduleWeekdayThursday;

  /// No description provided for @callScheduleWeekdayFriday.
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get callScheduleWeekdayFriday;

  /// No description provided for @callScheduleWeekdaySaturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get callScheduleWeekdaySaturday;

  /// No description provided for @callScheduleWeekdaySunday.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get callScheduleWeekdaySunday;

  /// Label for the member picker on a weekday row.
  ///
  /// In en, this message translates to:
  /// **'Caller'**
  String get callScheduleCallerLabel;

  /// Picker option for a weekday with no assigned caller.
  ///
  /// In en, this message translates to:
  /// **'No caller'**
  String get callScheduleNoCaller;

  /// Label for the time picker on a weekday row.
  ///
  /// In en, this message translates to:
  /// **'Call time'**
  String get callScheduleTimeLabel;

  /// Save button on the caller roster page.
  ///
  /// In en, this message translates to:
  /// **'Save schedule'**
  String get callScheduleSave;

  /// Confirmation after saving the caller roster.
  ///
  /// In en, this message translates to:
  /// **'Caller schedule saved'**
  String get callScheduleSaved;

  /// Error shown when saving the caller roster fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to save caller schedule'**
  String get callScheduleSaveFailed;

  /// Error shown when the member list cannot be read.
  ///
  /// In en, this message translates to:
  /// **'Failed to load group members'**
  String get callScheduleMembersLoadFailed;

  /// Title of the Home card shown to today's caller.
  ///
  /// In en, this message translates to:
  /// **'You\'re the caller today'**
  String get callerCardTitle;

  /// Group name and call time under the caller card title.
  ///
  /// In en, this message translates to:
  /// **'{group} · {time}'**
  String callerCardSubtitle(String group, String time);

  /// Label above the editable share message on the caller card.
  ///
  /// In en, this message translates to:
  /// **'Message to share'**
  String get callerCardMessageLabel;

  /// Shown on the caller card when today has no scheduled reading.
  ///
  /// In en, this message translates to:
  /// **'No reading scheduled today'**
  String get callerNoReadingToday;

  /// Default share message for the day's caller.
  ///
  /// In en, this message translates to:
  /// **'Today {group} is reading {reading}. Our call is at {time}. Open Bible Read: {link}'**
  String callerShareMessage(
      String group, String reading, String time, String link);

  /// Default share message when today has no scheduled reading.
  ///
  /// In en, this message translates to:
  /// **'{group}\'s call is at {time}. Open Bible Read: {link}'**
  String callerShareMessageNoReading(String group, String time, String link);

  /// Button that copies the caller's message.
  ///
  /// In en, this message translates to:
  /// **'Copy text'**
  String get callerCardCopy;

  /// Button that opens the share sheet with the caller's message.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get callerCardShare;

  /// Button that offers a calendar link for the caller's day.
  ///
  /// In en, this message translates to:
  /// **'Add to calendar'**
  String get callerCardCalendar;

  /// Confirmation after copying the caller's message.
  ///
  /// In en, this message translates to:
  /// **'Text copied'**
  String get callerCardCopied;

  /// Error shown when the share sheet cannot open.
  ///
  /// In en, this message translates to:
  /// **'Could not open sharing'**
  String get callerCardShareFailed;

  /// Error shown when the calendar link cannot open.
  ///
  /// In en, this message translates to:
  /// **'Could not open calendar'**
  String get callerCardCalendarFailed;

  /// Title of the calendar event for the caller's day.
  ///
  /// In en, this message translates to:
  /// **'{group} Bible reading call'**
  String callerCalendarTitle(String group);

  /// Description of the calendar event for the caller's day.
  ///
  /// In en, this message translates to:
  /// **'Reading: {reading}'**
  String callerCalendarDetails(String reading);

  /// Heading above the caller's attendance picker on the Today caller card.
  ///
  /// In en, this message translates to:
  /// **'Who was on the call?'**
  String get callerCheckInTitle;

  /// Explanation under the attendance picker heading.
  ///
  /// In en, this message translates to:
  /// **'Mark today\'s Reading for people who agreed to caller check-in. They can undo it.'**
  String get callerCheckInSubtitle;

  /// Shown on a member who has already marked today's Reading.
  ///
  /// In en, this message translates to:
  /// **'Already marked'**
  String get callerCheckInMarked;

  /// Label on the caller check-in button before anyone is selected.
  ///
  /// In en, this message translates to:
  /// **'Mark reading'**
  String get callerCheckInAction;

  /// Button that marks today's Reading for everyone selected on the caller card.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Mark reading for 1 person} other{Mark reading for {count} people}}'**
  String callerCheckInSubmit(int count);

  /// Confirmation after the caller marks attendees' Reading.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Reading marked for 1 person} other{Reading marked for {count} people}}'**
  String callerCheckInDone(int count);

  /// SnackBar shown when caller check-in fails.
  ///
  /// In en, this message translates to:
  /// **'Could not mark today\'s Reading. Try again.'**
  String get callerCheckInFailed;

  /// Title of the member-facing switch agreeing to be marked by the Group's caller.
  ///
  /// In en, this message translates to:
  /// **'Caller check-in'**
  String get groupMembersCallerCheckInTitle;

  /// Explanation of the member-facing caller check-in agreement.
  ///
  /// In en, this message translates to:
  /// **'Let your Group\'s caller mark today\'s Reading for you after the call. You can undo it anytime.'**
  String get groupMembersCallerCheckInSubtitle;

  /// SnackBar shown when saving the caller check-in agreement fails.
  ///
  /// In en, this message translates to:
  /// **'Could not update caller check-in. Try again.'**
  String get groupMembersCallerCheckInFailed;

  /// Switch for a private next-morning invitation to catch up when a Group Reading was left unmarked.
  ///
  /// In en, this message translates to:
  /// **'Catch-up reminders'**
  String get settingsCatchUpReminders;

  /// Settings section title.
  ///
  /// In en, this message translates to:
  /// **'Privacy & support'**
  String get settingsPrivacySection;

  /// Subtitle of the Privacy Policy row.
  ///
  /// In en, this message translates to:
  /// **'How we collect, use, and protect your data'**
  String get settingsPrivacySubtitle;

  /// Subtitle of the Terms of Service row.
  ///
  /// In en, this message translates to:
  /// **'Rules for using Bible Read'**
  String get settingsTermsSubtitle;

  /// Privacy choices row title.
  ///
  /// In en, this message translates to:
  /// **'Your privacy choices'**
  String get settingsPrivacyChoices;

  /// Privacy choices row subtitle.
  ///
  /// In en, this message translates to:
  /// **'Access, correct, or delete your personal data'**
  String get settingsPrivacyChoicesSubtitle;

  /// Support row title.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get settingsSupport;

  /// Support row subtitle.
  ///
  /// In en, this message translates to:
  /// **'FAQs and contact'**
  String get settingsSupportSubtitle;

  /// Settings section title.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccountSection;

  /// Delete account row title.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get settingsDeleteAccount;

  /// Delete account row subtitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently remove your account and all reading data'**
  String get settingsDeleteAccountSubtitle;

  /// Name of the Old Testament as a read-through scope.
  ///
  /// In en, this message translates to:
  /// **'Old Testament'**
  String get readThroughModelScopeOldTestament;

  /// Name of the New Testament as a read-through scope.
  ///
  /// In en, this message translates to:
  /// **'New Testament'**
  String get readThroughModelScopeNewTestament;

  /// Name of the whole Bible as a read-through scope.
  ///
  /// In en, this message translates to:
  /// **'Whole Bible'**
  String get readThroughModelScopeWholeBible;

  /// Full month name for a read-through completion date; month is m1..m12.
  ///
  /// In en, this message translates to:
  /// **'{month, select, m1{January} m2{February} m3{March} m4{April} m5{May} m6{June} m7{July} m8{August} m9{September} m10{October} m11{November} m12{December} other{?}}'**
  String readThroughModelMonthName(String month);

  /// Read-through completion date known to the month, e.g. March 2011.
  ///
  /// In en, this message translates to:
  /// **'{month} {year}'**
  String readThroughModelDateMonth(String month, String year);

  /// Read-through completion date known to the day, e.g. 12 March 2011.
  ///
  /// In en, this message translates to:
  /// **'{day} {month} {year}'**
  String readThroughModelDateDay(String day, String month, String year);

  /// Ordinal number (1st, 2nd...). suffix is the English suffix category st/nd/rd/th; other languages may ignore it. In Spanish it qualifies feminine nouns (vez, Biblia).
  ///
  /// In en, this message translates to:
  /// **'{suffix, select, st{{n}st} nd{{n}nd} rd{{n}rd} other{{n}th}}'**
  String readThroughModelOrdinal(String suffix, int n);

  /// Badge line for which read-through this is, e.g. 3rd time.
  ///
  /// In en, this message translates to:
  /// **'{ordinal} time'**
  String readThroughModelOrdinalTime(String ordinal);

  /// Feed banner headline when a member finishes a read-through; scope is ot, nt or bible.
  ///
  /// In en, this message translates to:
  /// **'{scope, select, ot{Finished the Old Testament} nt{Finished the New Testament} other{Finished the Whole Bible}}'**
  String milestoneAnnouncerHeadline(String scope);

  /// Feed banner detail: which read-through this is, e.g. 3rd time through.
  ///
  /// In en, this message translates to:
  /// **'{ordinal} time through'**
  String milestoneAnnouncerTimesThrough(String ordinal);

  /// Feed banner detail when the read-through also completed a whole Bible.
  ///
  /// In en, this message translates to:
  /// **'{times} · and a {ordinal} whole Bible'**
  String milestoneAnnouncerDetailWithBible(String times, String ordinal);

  /// Title of the daily reading reminder notification.
  ///
  /// In en, this message translates to:
  /// **'Daily Reminder'**
  String get reminderServiceNotificationTitle;

  /// Body of the daily reading reminder notification.
  ///
  /// In en, this message translates to:
  /// **'Time to read your Bible!'**
  String get reminderServiceNotificationBody;

  /// Android notification channel name, shown in system settings.
  ///
  /// In en, this message translates to:
  /// **'Daily Reminder'**
  String get reminderServiceChannelName;

  /// Android notification channel description, shown in system settings.
  ///
  /// In en, this message translates to:
  /// **'Daily reminder to read the Bible'**
  String get reminderServiceChannelDescription;

  /// Snackbar when saving the reading/check-in sync choice fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save your choice. We\'ll ask again next time.'**
  String get habitLifecycleSaveChoiceFailed;

  /// Snackbar when a reading saved but today's daily check-in could not be recorded.
  ///
  /// In en, this message translates to:
  /// **'Saved your reading, but couldn\'t mark you as showing up today.'**
  String get habitLifecycleShowUpFailed;

  /// Name shown for the reader on their own feed updates (pass to assembleFeed youName).
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get feedServiceYou;

  /// Name shown for a feed member whose name is unknown (pass to assembleFeed someoneName).
  ///
  /// In en, this message translates to:
  /// **'Someone'**
  String get feedServiceSomeone;

  /// Feed line for the reader's own reading.
  ///
  /// In en, this message translates to:
  /// **'You read {reading}'**
  String communityFeedReadMe(String reading);

  /// Feed line when the reader showed up without a reading.
  ///
  /// In en, this message translates to:
  /// **'You showed up'**
  String get communityFeedShowedUpMe;

  /// No description provided for @communityFeedFinishedOldTestamentMe.
  ///
  /// In en, this message translates to:
  /// **'You finished the Old Testament'**
  String get communityFeedFinishedOldTestamentMe;

  /// No description provided for @communityFeedFinishedNewTestamentMe.
  ///
  /// In en, this message translates to:
  /// **'You finished the New Testament'**
  String get communityFeedFinishedNewTestamentMe;

  /// No description provided for @communityFeedFinishedWholeBibleMe.
  ///
  /// In en, this message translates to:
  /// **'You finished the Whole Bible'**
  String get communityFeedFinishedWholeBibleMe;

  /// Eyebrow above the Group Streak count on the Circle tab.
  ///
  /// In en, this message translates to:
  /// **'Group streak'**
  String get groupStreakLabel;

  /// Group Streak count: consecutive reading days the Group has read together.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day together} other{{count} days together}}'**
  String groupStreakDays(int count);

  /// Gentle Group Streak copy when there is no current streak yet.
  ///
  /// In en, this message translates to:
  /// **'Show up together to start a streak'**
  String get groupStreakStart;

  /// Bold heading of the California Notice at Collection (keep the trailing space).
  ///
  /// In en, this message translates to:
  /// **'Notice at Collection: '**
  String get noticeAtCollectionTitle;

  /// Body of the Notice at Collection, before the legal links (keep the trailing space).
  ///
  /// In en, this message translates to:
  /// **'We collect your reading activity and diagnostic data to run the app. If you sign in with Google, Apple, or email, we also receive your name, email, and profile photo. We do not sell your personal information. '**
  String get noticeAtCollectionBody;

  /// Shorter Notice at Collection for the welcome screen, including its trailing space.
  ///
  /// In en, this message translates to:
  /// **'We collect your reading activity and diagnostic data to run the app, plus your name, email, and photo if you sign in. We don\'t sell your personal information. '**
  String get noticeAtCollectionBriefBody;

  /// Saved description of an in-order plan.
  ///
  /// In en, this message translates to:
  /// **'Read the Bible sequentially from Genesis to Revelation.'**
  String get createPlanDescriptionSequential;

  /// Saved description of a balanced plan.
  ///
  /// In en, this message translates to:
  /// **'Read portions of the Old and New Testaments daily.'**
  String get createPlanDescriptionPortions;

  /// Saved description of a three Old, one New plan.
  ///
  /// In en, this message translates to:
  /// **'A balanced schedule: 3 OT chapters (6 days/week) and 1 NT chapter (5 days/week).'**
  String get createPlanDescriptionThreeOldOneNew;

  /// Saved description of an Old Testament plan.
  ///
  /// In en, this message translates to:
  /// **'Complete the Old Testament.'**
  String get createPlanDescriptionOldTestament;

  /// Saved description of a New Testament plan.
  ///
  /// In en, this message translates to:
  /// **'Complete the New Testament.'**
  String get createPlanDescriptionNewTestament;

  /// No description provided for @webPhotoLabel.
  ///
  /// In en, this message translates to:
  /// **'An open Bible on a wooden sill in morning light'**
  String get webPhotoLabel;

  /// No description provided for @webLandingSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'A small thing, every day, with others'**
  String get webLandingSectionTitle;

  /// No description provided for @webLandingReadTitle.
  ///
  /// In en, this message translates to:
  /// **'Say you read today'**
  String get webLandingReadTitle;

  /// No description provided for @webLandingReadBody.
  ///
  /// In en, this message translates to:
  /// **'One press. Your days shown up only ever go up, even after a week away.'**
  String get webLandingReadBody;

  /// No description provided for @webLandingGroupTitle.
  ///
  /// In en, this message translates to:
  /// **'Read with your group'**
  String get webLandingGroupTitle;

  /// No description provided for @webLandingGroupBody.
  ///
  /// In en, this message translates to:
  /// **'See who has read, and answer with an Amen.'**
  String get webLandingGroupBody;

  /// No description provided for @webLandingNameElias.
  ///
  /// In en, this message translates to:
  /// **'Elias'**
  String get webLandingNameElias;

  /// No description provided for @webLandingNameNaomi.
  ///
  /// In en, this message translates to:
  /// **'Naomi'**
  String get webLandingNameNaomi;

  /// No description provided for @webLandingNameRuth.
  ///
  /// In en, this message translates to:
  /// **'Ruth'**
  String get webLandingNameRuth;

  /// No description provided for @webLandingBehindTitle.
  ///
  /// In en, this message translates to:
  /// **'Fall behind, and come back'**
  String get webLandingBehindTitle;

  /// No description provided for @webLandingBehindBody.
  ///
  /// In en, this message translates to:
  /// **'Catch up when you can, or adjust the pace of your plan.'**
  String get webLandingBehindBody;

  /// No description provided for @webLandingPlanName.
  ///
  /// In en, this message translates to:
  /// **'Bible in a Year'**
  String get webLandingPlanName;

  /// No description provided for @webLandingProgress.
  ///
  /// In en, this message translates to:
  /// **'211 of 260 readings'**
  String get webLandingProgress;

  /// No description provided for @webLandingStartTitle.
  ///
  /// In en, this message translates to:
  /// **'Start with today'**
  String get webLandingStartTitle;

  /// No description provided for @webLandingCodeBody.
  ///
  /// In en, this message translates to:
  /// **'Were you given a group code? Create an account first, then enter it under Circle.'**
  String get webLandingCodeBody;

  /// No description provided for @webContinueWithApple.
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get webContinueWithApple;

  /// No description provided for @webOrUseEmail.
  ///
  /// In en, this message translates to:
  /// **'or use your email'**
  String get webOrUseEmail;

  /// No description provided for @webPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'At least 6 characters'**
  String get webPasswordHint;

  /// No description provided for @webShow.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get webShow;

  /// No description provided for @webHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get webHide;

  /// No description provided for @webStartWithoutAccount.
  ///
  /// In en, this message translates to:
  /// **'Start without an account'**
  String get webStartWithoutAccount;

  /// No description provided for @webLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get webLanguage;

  /// No description provided for @webLanguageBrowser.
  ///
  /// In en, this message translates to:
  /// **'Browser\'s language'**
  String get webLanguageBrowser;

  /// No description provided for @webLanguageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get webLanguageEnglish;

  /// No description provided for @webLanguageSpanish.
  ///
  /// In en, this message translates to:
  /// **'Español'**
  String get webLanguageSpanish;

  /// No description provided for @webAmensBody.
  ///
  /// In en, this message translates to:
  /// **'When someone says Amen to your reading'**
  String get webAmensBody;

  /// No description provided for @webNudgesBody.
  ///
  /// In en, this message translates to:
  /// **'When someone in your circle says hello'**
  String get webNudgesBody;

  /// No description provided for @webCallerBody.
  ///
  /// In en, this message translates to:
  /// **'On the mornings you lead the group’s call'**
  String get webCallerBody;

  /// No description provided for @webDeleteReading.
  ///
  /// In en, this message translates to:
  /// **'Delete reading data'**
  String get webDeleteReading;

  /// No description provided for @webDeleteReadingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Permanently remove your reading on this browser'**
  String get webDeleteReadingSubtitle;

  /// No description provided for @webDeleteReadingTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your reading?'**
  String get webDeleteReadingTitle;

  /// No description provided for @webDeleteReadingBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes the reading and streak saved for this guest. It cannot be undone.'**
  String get webDeleteReadingBody;

  /// No description provided for @webDeleteReadingConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete reading'**
  String get webDeleteReadingConfirm;

  /// Label above suggested plans when the reader has none.
  ///
  /// In en, this message translates to:
  /// **'Good places to begin'**
  String get webStartTitle;

  /// Suggested plan covering all 66 books.
  ///
  /// In en, this message translates to:
  /// **'The whole Bible'**
  String get webStartWholeBible;

  /// Size of the whole Bible plan.
  ///
  /// In en, this message translates to:
  /// **'1,189 chapters, about a year'**
  String get webStartWholeBibleDetail;

  /// Size of the New Testament plan.
  ///
  /// In en, this message translates to:
  /// **'260 chapters, about 3 months'**
  String get webStartNewTestamentDetail;

  /// Suggested plan covering the four Gospels.
  ///
  /// In en, this message translates to:
  /// **'The Gospels'**
  String get webStartGospels;

  /// Size of the Gospels plan.
  ///
  /// In en, this message translates to:
  /// **'89 chapters, about a month'**
  String get webStartGospelsDetail;

  /// Suggested plan covering the Psalms.
  ///
  /// In en, this message translates to:
  /// **'Psalms'**
  String get webStartPsalms;

  /// Size of the Psalms plan.
  ///
  /// In en, this message translates to:
  /// **'150 psalms, about 2 months'**
  String get webStartPsalmsDetail;

  /// Link to the Library page.
  ///
  /// In en, this message translates to:
  /// **'Open the Library'**
  String get webOpenLibrary;

  /// A book read this time through.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get webBookRead;

  /// A book partly read this time through.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get webBookReading;

  /// A book not started this time through.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get webBookNotYet;

  /// Closes a dialog.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get webClose;

  /// Plan menu item that opens the schedule.
  ///
  /// In en, this message translates to:
  /// **'View schedule'**
  String get webViewSchedule;

  /// Library progress before the first full read-through.
  ///
  /// In en, this message translates to:
  /// **'{done} of 66 books read so far.'**
  String webLibraryFirstTime(int done);

  /// Library progress after a full read-through.
  ///
  /// In en, this message translates to:
  /// **'You’ve been all the way through {times, plural, =1{once} other{{times} times}}. This time, {done} of 66 books so far.'**
  String webLibraryProgress(int times, int done);

  /// Library legend.
  ///
  /// In en, this message translates to:
  /// **'Read this time'**
  String get webLibraryReadThisTime;

  /// Library legend.
  ///
  /// In en, this message translates to:
  /// **'Reading now'**
  String get webLibraryReadingNow;

  /// Library legend: read in an earlier time through.
  ///
  /// In en, this message translates to:
  /// **'Read before'**
  String get webLibraryReadBefore;

  /// A count, such as 5 of 12.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String webCountOf(int done, int total);

  /// Library section heading.
  ///
  /// In en, this message translates to:
  /// **'Epistles and Revelation'**
  String get webLibraryEpistles;

  /// Heading of a new plan's preview before it has a name.
  ///
  /// In en, this message translates to:
  /// **'Your plan'**
  String get webPlanYours;

  /// Heading of a new group plan's preview before it has a name.
  ///
  /// In en, this message translates to:
  /// **'Your group'**
  String get webPlanYourGroup;

  /// Opens the full list of a new plan's days.
  ///
  /// In en, this message translates to:
  /// **'Show more days'**
  String get webPlanShowMoreDays;

  /// Shown in the preview of a new plan with no books.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one book to see your days.'**
  String get webPlanChooseBook;

  /// Heading of the pace comparison.
  ///
  /// In en, this message translates to:
  /// **'What changes'**
  String get webPaceWhatChanges;

  /// Column heading: the current schedule.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get webPaceNow;

  /// Column heading: the schedule after the change.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get webPaceNew;

  /// Row label in the pace comparison.
  ///
  /// In en, this message translates to:
  /// **'Last day'**
  String get webPaceLastDay;

  /// Row label in the pace comparison.
  ///
  /// In en, this message translates to:
  /// **'Readings behind'**
  String get webPaceReadingsBehind;

  /// The most chapters on one day.
  ///
  /// In en, this message translates to:
  /// **'Up to {count}'**
  String webPaceUpTo(int count);

  /// When a plan ends.
  ///
  /// In en, this message translates to:
  /// **'Ends {date}'**
  String webPaceEnds(String date);

  /// Reassures the reader that finished readings are kept.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The reading you’ve finished stays read.} other{The {count} readings you’ve finished stay read.}}'**
  String webPaceKept(int count);

  /// Heading of the upcoming readings under the new pace.
  ///
  /// In en, this message translates to:
  /// **'Your next days'**
  String get webPaceNextDays;

  /// Applies the chosen pace.
  ///
  /// In en, this message translates to:
  /// **'Use this pace'**
  String get webPaceUse;

  /// Note above the readings left behind.
  ///
  /// In en, this message translates to:
  /// **'Any order, no rush.'**
  String get webScheduleBehindHint;

  /// Marks one reading as read.
  ///
  /// In en, this message translates to:
  /// **'Mark read'**
  String get webScheduleMarkRead;

  /// Tooltip of the arrow to the previous month.
  ///
  /// In en, this message translates to:
  /// **'Earlier month'**
  String get webScheduleEarlierMonth;

  /// Tooltip of the arrow to the next month.
  ///
  /// In en, this message translates to:
  /// **'Later month'**
  String get webScheduleLaterMonth;

  /// Caption of a reading left behind.
  ///
  /// In en, this message translates to:
  /// **'To revisit'**
  String get webScheduleToRevisit;

  /// Caption of today's reading once read.
  ///
  /// In en, this message translates to:
  /// **'Today, read'**
  String get webScheduleTodayRead;

  /// The first and last day of a plan.
  ///
  /// In en, this message translates to:
  /// **'{start} – {end}'**
  String webScheduleDates(String start, String end);

  /// Number of people in a group.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String webGroupPeople(int count);

  /// Marks today's row in a group schedule.
  ///
  /// In en, this message translates to:
  /// **'{date} · Today'**
  String webGroupTodayDate(String date);

  /// Label of the join code field on the website.
  ///
  /// In en, this message translates to:
  /// **'Group code'**
  String get webGroupCodeLabel;

  /// Help under the join code field.
  ///
  /// In en, this message translates to:
  /// **'Six letters and numbers. You can paste the whole invite link too.'**
  String get webGroupCodeNote;

  /// Shown before joining a group.
  ///
  /// In en, this message translates to:
  /// **'People in this group will see your name and the days you read.'**
  String get webJoinSeenBy;

  /// Button that opens the Circle tab.
  ///
  /// In en, this message translates to:
  /// **'Go to Circle'**
  String get webGoToCircle;

  /// Heading beside the join code field.
  ///
  /// In en, this message translates to:
  /// **'No code?'**
  String get webNoCode;

  /// Detail under Find a group.
  ///
  /// In en, this message translates to:
  /// **'Browse groups open to anyone'**
  String get webFindGroupDetail;

  /// Detail under Create a group.
  ///
  /// In en, this message translates to:
  /// **'Start a plan to read together'**
  String get webCreateGroupDetail;

  /// Detail under Enter a code.
  ///
  /// In en, this message translates to:
  /// **'Someone shared one with you'**
  String get webEnterCodeDetail;

  /// Heading beside the invite card.
  ///
  /// In en, this message translates to:
  /// **'Looking for a group?'**
  String get webLookingForGroup;

  /// Under the group name on the invite card.
  ///
  /// In en, this message translates to:
  /// **'Anyone with this code can join.'**
  String get webInviteAnyone;

  /// Button that copies the invite link.
  ///
  /// In en, this message translates to:
  /// **'Copy invite link'**
  String get webCopyInviteLink;

  /// Confirmation after copying the invite link.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get webInviteLinkCopied;

  /// Button that replaces the join code.
  ///
  /// In en, this message translates to:
  /// **'Get a new code'**
  String get webNewCode;

  /// Read out for the letter tiles of a join code.
  ///
  /// In en, this message translates to:
  /// **'Code: {code}'**
  String webCodeSemantics(String code);

  /// Intro on the Find a group page.
  ///
  /// In en, this message translates to:
  /// **'Join an open group to read together. People in it will see your name and the days you read.'**
  String get webFindGroupIntro;

  /// Before the Enter a code link.
  ///
  /// In en, this message translates to:
  /// **'Have a code instead?'**
  String get webHaveCodeInstead;

  /// Empty Circle on the website.
  ///
  /// In en, this message translates to:
  /// **'Your Circle is everyone you share a group with. Join one, or start your own and invite people.'**
  String get webEmptyCircleBody;

  /// Detail on the Have a code card.
  ///
  /// In en, this message translates to:
  /// **'Enter the code or link a friend sent you.'**
  String get webEmptyCodeDetail;

  /// Detail on the Create a group card.
  ///
  /// In en, this message translates to:
  /// **'Choose a reading, then invite people to it.'**
  String get webEmptyCreateDetail;

  /// Heading of the list of people on the Circle page.
  ///
  /// In en, this message translates to:
  /// **'Your circle today'**
  String get webCircleToday;

  /// Detail under Leave group.
  ///
  /// In en, this message translates to:
  /// **'The group carries on for everyone else'**
  String get webGroupLeaveDetail;

  /// Detail under Delete group.
  ///
  /// In en, this message translates to:
  /// **'Ends the group for every member'**
  String get webGroupDeleteDetail;

  /// Title of the signed-out invite page.
  ///
  /// In en, this message translates to:
  /// **'You’re invited to read together'**
  String get webInviteTitle;

  /// Body of the signed-out invite page.
  ///
  /// In en, this message translates to:
  /// **'Create an account and we’ll take you straight to the group.'**
  String get webInviteBody;

  /// Label of the code on the invite page.
  ///
  /// In en, this message translates to:
  /// **'Your group code'**
  String get webInviteYourCode;

  /// Link on the signed-out invite page, on phones and tablets, that opens the invite in the phone app.
  ///
  /// In en, this message translates to:
  /// **'Open in the app'**
  String get webInviteOpenApp;

  /// Name of a weekday caller menu.
  ///
  /// In en, this message translates to:
  /// **'{day}, caller'**
  String webCallerSemantics(String day);

  /// Name of a weekday call time button.
  ///
  /// In en, this message translates to:
  /// **'{day}, call time'**
  String webCallTimeSemantics(String day);

  /// Hint of the public group search field.
  ///
  /// In en, this message translates to:
  /// **'Search groups'**
  String get webFindGroupSearch;

  /// When the search finds nothing.
  ///
  /// In en, this message translates to:
  /// **'No groups match that. Try another name, or create your own.'**
  String get webFindGroupNoMatch;

  /// A member's row once a nudge has gone to them.
  ///
  /// In en, this message translates to:
  /// **'Nudge sent'**
  String get webNudgeSent;

  /// Under "2 readings behind" on Today.
  ///
  /// In en, this message translates to:
  /// **'Any order, no rush'**
  String get webTodayBehindSubtitle;

  /// Shown once the reader has checked in today.
  ///
  /// In en, this message translates to:
  /// **'You’ve shown up today'**
  String get webTodayShownUp;

  /// Shown once today's reading is marked, and read out for a check mark in the week list.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get webTodayRead;

  /// Heading over this week's readings.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get webTodayThisWeek;

  /// In the week list when the plan has no reading this week.
  ///
  /// In en, this message translates to:
  /// **'Nothing planned this week'**
  String get webTodayNothingThisWeek;

  /// How many people in the reader's groups have read today.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No one has read yet today} =1{1 read today} other{{count} read today}}'**
  String webTodayReaders(int count);

  /// Who has read today: up to two names, then how many more.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{names} & 1 other} other{{names} & {count} others}}'**
  String webTodayReadersMore(String names, int count);

  /// The two people who have read today.
  ///
  /// In en, this message translates to:
  /// **'{first} and {second}'**
  String webTodayTwoReaders(String first, String second);

  /// The reader, in the list of who has read today.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get webTodayYou;

  /// On a rest day with no later reading.
  ///
  /// In en, this message translates to:
  /// **'Nothing planned today.'**
  String get webTodayRestDay;

  /// On a rest day, when the next reading is tomorrow.
  ///
  /// In en, this message translates to:
  /// **'Nothing planned today. Next is {reading}, tomorrow.'**
  String webTodayRestNextTomorrow(String reading);

  /// On a rest day, with the day of the next reading.
  ///
  /// In en, this message translates to:
  /// **'Nothing planned today. Next is {reading}, {date}.'**
  String webTodayRestNextOn(String reading, String date);

  /// Under another plan's name on a rest day.
  ///
  /// In en, this message translates to:
  /// **'Next is {reading}, tomorrow'**
  String webTodayNextTomorrow(String reading);

  /// Under another plan's name on a rest day.
  ///
  /// In en, this message translates to:
  /// **'Next is {reading}, {date}'**
  String webTodayNextOn(String reading, String date);

  /// Opens the check-in.
  ///
  /// In en, this message translates to:
  /// **'Show up today'**
  String get webTodayShowUp;

  /// Large heading once a plan's last day has passed.
  ///
  /// In en, this message translates to:
  /// **'Finish at your pace'**
  String get webTodayFinishAtYourPace;

  /// Explains a plan whose last day has passed.
  ///
  /// In en, this message translates to:
  /// **'{remaining, plural, =1{1 reading left of {total}. The window closed on {date}, but it stays here until you finish. No rush.} other{{remaining} readings left of {total}. The window closed on {date}, but it stays here until you finish. No rush.}}'**
  String webTodayEndedBody(int remaining, int total, String date);

  /// Heading over the unread readings of a plan that has ended.
  ///
  /// In en, this message translates to:
  /// **'Readings left'**
  String get webTodayReadingsLeft;

  /// The day an unread reading was planned for.
  ///
  /// In en, this message translates to:
  /// **'From {date}'**
  String webTodayFromDate(String date);

  /// Opens the new plan page.
  ///
  /// In en, this message translates to:
  /// **'Start your next plan'**
  String get webTodayNextPlan;

  /// Under "Start your next plan".
  ///
  /// In en, this message translates to:
  /// **'Keep going once this one is done'**
  String get webTodayNextPlanSubtitle;

  /// Heading over Today before the first plan.
  ///
  /// In en, this message translates to:
  /// **'Your reading'**
  String get webTodayYourReading;

  /// Small label on the card that invites to a first plan.
  ///
  /// In en, this message translates to:
  /// **'Your first plan'**
  String get webTodayFirstPlan;

  /// Under "Start a reading plan".
  ///
  /// In en, this message translates to:
  /// **'Optional: a gentle rhythm to read by, on your own or together.'**
  String get webTodayFirstPlanBody;

  /// Opens the new plan page.
  ///
  /// In en, this message translates to:
  /// **'Choose what to read'**
  String get webTodayChooseReading;

  /// Heading over four ready-made choices for a first plan.
  ///
  /// In en, this message translates to:
  /// **'Good places to begin'**
  String get webTodayGoodPlaces;

  /// A choice for a first plan.
  ///
  /// In en, this message translates to:
  /// **'The whole Bible'**
  String get webTodayWholeBible;

  /// Size of a first plan.
  ///
  /// In en, this message translates to:
  /// **'1,189 chapters, about a year'**
  String get webTodayWholeBibleSubtitle;

  /// Size of a first plan.
  ///
  /// In en, this message translates to:
  /// **'260 chapters, about 3 months'**
  String get webTodayNewTestamentSubtitle;

  /// A choice for a first plan.
  ///
  /// In en, this message translates to:
  /// **'The Gospels'**
  String get webTodayGospels;

  /// Size of a first plan.
  ///
  /// In en, this message translates to:
  /// **'89 chapters, about a month'**
  String get webTodayGospelsSubtitle;

  /// Size of a first plan.
  ///
  /// In en, this message translates to:
  /// **'150 psalms, about 2 months'**
  String get webTodayPsalmsSubtitle;

  /// Under "Show up today".
  ///
  /// In en, this message translates to:
  /// **'Any reading counts, plan or not'**
  String get webTodayShowUpSubtitle;

  /// Under "Find a group".
  ///
  /// In en, this message translates to:
  /// **'Join an open group to read together'**
  String get webTodayFindGroupSubtitle;

  /// Under "Have a code?".
  ///
  /// In en, this message translates to:
  /// **'Enter one a friend sent you'**
  String get webTodayHaveCodeSubtitle;

  /// The one-time question after the first plan reading.
  ///
  /// In en, this message translates to:
  /// **'When you finish a reading from a plan, should it also count as showing up for the day? Your daily habit can stand on its own. This just saves you the second tap.'**
  String get webSyncBody;

  /// Under the one-time question.
  ///
  /// In en, this message translates to:
  /// **'You can change this anytime in Settings.'**
  String get webSyncSettingsHint;

  /// Under "Did you read today?" beside a tear-off calendar.
  ///
  /// In en, this message translates to:
  /// **'Tear off today’s page.'**
  String get webCheckInTearHint;

  /// Read out for the calendar page that checks in when pressed.
  ///
  /// In en, this message translates to:
  /// **'I read today'**
  String get webCheckInTearLabel;

  /// On the calendar page that checks in when pressed.
  ///
  /// In en, this message translates to:
  /// **'I read'**
  String get webCheckInIRead;

  /// After checking in: how many others in the reader’s groups have read today; words is webCheckInCount.
  ///
  /// In en, this message translates to:
  /// **'{others, plural, =0{You read today.} =1{You and one other read today.} other{You and {words} others read today.}}'**
  String webCheckInReaders(int others, String words);

  /// A small number in words, for webCheckInReaders.
  ///
  /// In en, this message translates to:
  /// **'{key, select, n2{two} n3{three} n4{four} n5{five} n6{six} n7{seven} n8{eight} n9{nine} n10{ten} other{{count}}}'**
  String webCheckInCount(String key, int count);

  /// Closes the check-in without checking in.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get webCheckInNotYet;

  /// Read out for a day of the week the reader checked in.
  ///
  /// In en, this message translates to:
  /// **'{date}, shown up'**
  String webCheckInDayShownUp(String date);

  /// Read out for today in the week.
  ///
  /// In en, this message translates to:
  /// **'{date}, today'**
  String webCheckInDayToday(String date);

  /// Small label over the celebration of a finished testament.
  ///
  /// In en, this message translates to:
  /// **'{scope}, lap {lap}'**
  String webFinishedLap(String scope, int lap);

  /// The day a testament was finished.
  ///
  /// In en, this message translates to:
  /// **'Finished {date}.'**
  String webFinishedOn(String date);

  /// Read out for the picture of the testament’s books.
  ///
  /// In en, this message translates to:
  /// **'{testament, select, old{All 39 Old Testament books read} other{All 27 New Testament books read}}'**
  String webFinishedBooks(String testament);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
