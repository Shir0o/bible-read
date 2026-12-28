// The Path pages laid out for the website: every page, at every width.
import 'package:bible_read/l10n/app_localizations.dart';
import 'package:bible_read/models/group_schedule.dart';
import 'package:bible_read/models/reading_plan.dart';
import 'package:bible_read/models/reading_plan_progress.dart';
import 'package:bible_read/pages/adjust_pace_page.dart';
import 'package:bible_read/pages/bible_progress_page.dart';
import 'package:bible_read/pages/create_plan_page.dart';
import 'package:bible_read/pages/journey_page.dart';
import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/services/plan_pace.dart';
import 'package:bible_read/services/vibration_service.dart';
import 'package:bible_read/theme/app_theme.dart';
import 'package:bible_read/theme/breakpoints.dart';
import 'package:bible_read/widgets/group_plan_keys.dart';
import 'package:bible_read/widgets/web_page_parts.dart';
import 'package:bible_read/widgets/web_schedule.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubVibrationService extends VibrationService {
  const _StubVibrationService();
  @override
  Future<void> tap() async {}
  @override
  Future<void> lightImpact() async {}
  @override
  Future<void> mediumImpact() async {}
}

/// The mock's default photo is a picture on someone else's server.
// ignore: must_be_immutable
class _User extends MockUser {
  _User() : super(uid: 'u1', displayName: 'Sam');

  @override
  String? get photoURL => null;
}

const _laptop = Size(1440, 900);
const _tablet = Size(834, 1194);
const _phone = Size(390, 844);

/// 20 days ago; the two days before today are not read.
const _past = 20;

DateTime _day(int offset) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + offset);
}

late FakeFirebaseFirestore _firestore;

Future<void> _seedPlan() async {
  final plan = ReadingPlan(
    id: 'p1',
    title: 'Bible in a Year',
    description: 'Four Old Testament chapters and one New',
    durationDays: 40,
    tags: const [],
    schedule: [
      for (var i = 0; i < 40; i++)
        ReadingPlanDay(
          day: i + 1,
          readings: ['Psalms ${i * 2 + 1}', 'Psalms ${i * 2 + 2}'],
        ),
    ],
  );
  await _firestore
      .collection('custom_plans')
      .doc('p1')
      .set({...plan.toJson(), 'userId': 'u1'});
  await _firestore.doc('users/u1/plan_progress/p1').set(
        UserPlanProgress(
          planId: 'p1',
          userId: 'u1',
          startDate: _day(-_past),
          completedDays: [for (var d = 1; d <= _past - 2; d++) d],
        ).toFirestore(),
      );
}

Future<void> _seedGroup({required String owner}) async {
  final group = _firestore.collection('groups').doc('g1');
  await group.set({'name': 'Morning Light', 'ownerUid': owner});
  for (final uid in ['u1', 'u2']) {
    await group.collection('members').doc(uid).set({
      'uid': uid,
      'name': uid == 'u1' ? 'Sam' : 'Elias',
      'role': uid == owner ? 'owner' : 'member',
    });
  }
  for (var i = 0; i < 24; i++) {
    final date = _day(i - 13);
    final id = PlanPace.dateId(date);
    await group.collection('schedule').doc(id).set(
          GroupSchedule(date: date, chapters: ['Luke ${i + 1}']).toFirestore(),
        );
    if (i >= 13) continue;
    await group
        .collection('progress')
        .doc(id)
        .collection('entries')
        .doc('u1')
        .set({
      'uid': 'u1',
      'groupId': 'g1',
      'dateId': id,
      'count': 1,
      'done': true
    });
  }
}

Future<AppLocalizations> _pumpPath(
  WidgetTester tester, {
  Size size = _laptop,
  double text = 1,
  Brightness brightness = Brightness.light,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.appTheme(AppTheme.seededColorScheme(brightness)),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: JourneyPage(
        auth: MockFirebaseAuth(
          mockUser: _User(),
          signedIn: true,
        ),
        firestore: _firestore,
        vibrationService: const _StubVibrationService(),
        dateProvider: DateTime.now,
      ),
    ),
  );
  await tester.pumpAndSettle(const Duration(milliseconds: 1200));
  return lookupAppLocalizations(locale);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle(const Duration(milliseconds: 1200));
}

/// Marking a reading waits on Firestore futures that only real time finishes.
Future<void> _mark(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await tester.pumpAndSettle();
}

typedef _Open = Future<void> Function(WidgetTester tester, AppLocalizations l);

/// How to reach each page from Path, and what it must show.
final _pages = <String, (_Open, Finder Function(AppLocalizations))>{
  'Path': ((_, __) async {}, (l) => find.text(l.journeyTitle)),
  'Library': (_openLibrary, (_) => find.byType(BibleProgressPage)),
  'New plan': (
    (tester, l) => _tap(tester, find.text(l.journeyNewPlan).first),
    (_) => find.byType(CreatePlanPage),
  ),
  'Schedule': (_openPlan, (_) => find.byType(WebScheduleView)),
  'Group plan': (_openGroup, (_) => find.byType(WebGroupScheduleView)),
  'Plan menu': (_openMenu, (l) => find.text(l.plansHubDeletePlan)),
  'Adjust pace': (
    (tester, l) async {
      await _openPlan(tester, l);
      await _tap(tester, find.text(l.adjustPaceTitle));
    },
    (_) => find.byType(AdjustPacePage),
  ),
  'Reschedule for everyone': (
    _openConfirm,
    (_) => find.byKey(GroupPlanKeys.rebuildConfirmDialog),
  ),
};

Future<void> _openLibrary(WidgetTester tester, AppLocalizations l) async {
  final link = find.text(l.webOpenLibrary);
  await _tap(
    tester,
    link.evaluate().isEmpty ? find.text(l.readThroughCardLibrary).last : link,
  );
}

Future<void> _openPlan(WidgetTester tester, AppLocalizations l) =>
    _tap(tester, find.text(l.plansHubContinue).first);

Future<void> _openGroup(WidgetTester tester, AppLocalizations l) =>
    _tap(tester, find.text(l.plansHubContinue).last);

Future<void> _openMenu(WidgetTester tester, AppLocalizations l) =>
    _tap(tester, find.byIcon(Icons.more_horiz).first);

Future<void> _openConfirm(WidgetTester tester, AppLocalizations l) async {
  await _openGroup(tester, l);
  await _tap(tester, find.text(l.adjustPaceTitle));
  await _tap(tester, find.text(l.webPaceUse));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // The real fonts, so that text takes the room it takes on the website.
    for (final (family, file) in [
      ('Hanken Grotesk', 'HankenGrotesk-VariableFont_wght.ttf'),
      ('Spectral', 'Spectral-Regular.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load('assets/fonts/$file')))
          .load();
    }
  });
  setUp(() async {
    ErrorLogger.muteForTest = true;
    Breakpoints.debugWeb = true;
    _firestore = FakeFirebaseFirestore();
    // Past the one-time question about counting a reading as showing up.
    await _firestore.doc('users/u1/settings/general').set({
      'syncPromptAnswered': true,
      'autoMarkPlanRead': true,
    });
  });
  tearDown(() => Breakpoints.debugWeb = null);

  group('every page fits', () {
    const cases = <(String, Size, double, Brightness, String)>[
      ('laptop', _laptop, 1, Brightness.light, 'en'),
      (
        'narrow laptop, dark, Spanish',
        Size(1100, 800),
        1,
        Brightness.dark,
        'es'
      ),
      ('laptop, large text', _laptop, 2, Brightness.light, 'es'),
      ('tablet', _tablet, 1, Brightness.light, 'es'),
      ('narrow tablet', Size(600, 900), 1, Brightness.light, 'es'),
      ('tablet, large text', _tablet, 2, Brightness.light, 'es'),
      ('phone', _phone, 1, Brightness.dark, 'es'),
      ('small phone', Size(320, 640), 1, Brightness.light, 'es'),
      ('small phone, large text', Size(320, 640), 2, Brightness.light, 'es'),
    ];
    for (final (name, size, text, brightness, language) in cases) {
      for (final MapEntry(key: page, value: (open, shown)) in _pages.entries) {
        testWidgets(
          '$page: $name',
          (tester) async {
            await _seedPlan();
            await _seedGroup(owner: 'u1');
            final l = await _pumpPath(
              tester,
              size: size,
              text: text,
              brightness: brightness,
              locale: Locale(language),
            );
            await open(tester, l);
            expect(shown(l), findsWidgets);
            expect(tester.takeException(), isNull);
            await expectLater(
              tester,
              meetsGuideline(iOSTapTargetGuideline),
            );
          },
          // Desktop browsers shrink buttons unless told not to.
          variant: TargetPlatformVariant.only(TargetPlatform.macOS),
        );
      }
      testWidgets('Path with no plans: $name', (tester) async {
        final l = await _pumpPath(
          tester,
          size: size,
          text: text,
          brightness: brightness,
          locale: Locale(language),
        );
        expect(find.text(l.plansHubEmptyTitle), findsOneWidget);
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
    }
  });

  testWidgets('Path sits in columns on a laptop and stacks on a phone', (
    tester,
  ) async {
    await _seedPlan();
    await _seedGroup(owner: 'u2');
    await _pumpPath(tester);
    Offset at(String text) => tester.getTopLeft(find.text(text).first);
    expect(at('Together').dy, at('On your own').dy);
    expect(at('Consistency').dy, at('On your own').dy);
    expect(at('Open the Library').dy, greaterThan(at('Consistency').dy));

    tester.view.physicalSize = _phone;
    await tester.pumpAndSettle();
    expect(at('Together').dx, at('On your own').dx);
    expect(at('Consistency').dy, greaterThan(at('Together').dy));
    expect(find.text('Open the Library'), findsNothing);
  });

  for (final (size, text) in [(const Size(600, 900), 1.0), (_tablet, 2.0)]) {
    testWidgets('cards stack at ${size.width.round()} with text x$text', (
      tester,
    ) async {
      await _seedPlan();
      await _seedGroup(owner: 'u2');
      final l = await _pumpPath(
        tester,
        size: size,
        text: text,
        locale: const Locale('es'),
      );
      final buttons = find.text(l.plansHubContinue);
      expect(buttons, findsNWidgets(2));
      // One line each, one card under the other.
      expect(tester.getSize(buttons.first).height, lessThan(30 * text));
      expect(
        tester.getTopLeft(buttons.last).dy,
        greaterThan(tester.getTopLeft(buttons.first).dy),
      );
    });
  }

  testWidgets('a good place to begin fills in the new plan form', (
    tester,
  ) async {
    await _pumpPath(tester);
    await _tap(tester, find.text('The Gospels'));
    await tester.enterText(
      find.byKey(const Key('create_plan_title')),
      'Gospels',
    );
    await _tap(tester, find.text('Start plan'));

    final plan =
        (await _firestore.collection('custom_plans').get()).docs.single;
    final days = ReadingPlan.fromJson(plan.data()).schedule;
    expect(days.first.readings.first, startsWith('Matthew'));
    expect(days.last.readings.last, 'John 21');
  });

  testWidgets('the schedule marks a missed day read and changes month', (
    tester,
  ) async {
    await _seedPlan();
    final l = await _pumpPath(tester);
    await _openPlan(tester, l);
    expect(find.text('Mark read'), findsNWidgets(2));
    await _mark(tester, find.text('Mark read').first);
    expect(find.text('Mark read'), findsOneWidget);
    final progress = await _firestore.doc('users/u1/plan_progress/p1').get();
    expect(progress.data()!['completedDays'], contains(_past - 1));

    final later = find.widgetWithIcon(IconButton, Icons.chevron_right);
    await _tap(tester, later);
    expect(find.text('Today').hitTestable(), findsOneWidget);
    await _tap(tester, find.text('Path'));
    expect(find.byType(WebScheduleView), findsNothing);
  });

  testWidgets('a member marks today with the group and can undo it', (
    tester,
  ) async {
    await _seedGroup(owner: 'u2');
    final l = await _pumpPath(tester, size: _tablet);
    await _openGroup(tester, l);
    expect(find.text('Members'), findsOneWidget);
    expect(find.text('Invite people'), findsOneWidget);
    expect(find.text('Adjust pace'), findsNothing);
    await _mark(tester, find.text('I read this with the group'));
    expect(find.text('I read this with the group'), findsNothing);
    expect(find.text('14 of 24 read'), findsOneWidget);
    await _mark(tester, find.text('Undo').first);
    expect(find.text('I read this with the group'), findsOneWidget);
  });

  testWidgets('the plan menu asks before it deletes', (tester) async {
    await _seedPlan();
    final l = await _pumpPath(tester, size: _phone);
    await _openMenu(tester, l);
    await _tap(tester, find.text('Delete plan'));
    await _tap(tester, find.text('Cancel'));
    expect(
      (await _firestore.doc('users/u1/plan_progress/p1').get()).exists,
      isTrue,
    );
    await _openMenu(tester, l);
    await _tap(tester, find.text('Delete plan'));
    await _tap(tester, find.text('Delete'));
    expect(
      (await _firestore.doc('users/u1/plan_progress/p1').get()).exists,
      isFalse,
    );
  });

  testWidgets('cancelling the reschedule keeps the page and the dates', (
    tester,
  ) async {
    await _seedGroup(owner: 'u1');
    final l = await _pumpPath(tester);
    await _openConfirm(tester, l);
    expect(find.text('Reschedule for everyone?'), findsOneWidget);
    expect(
      find.text('Chapters already read stay marked, like Luke 1.'),
      findsOneWidget,
    );
    await _tap(tester, find.text('Cancel'));
    expect(find.byType(WebGroupScheduleView), findsOneWidget);
    final group = await _firestore.doc('groups/g1').get();
    expect(group.data()!.containsKey('planConfig'), isFalse);
  });

  group('a Monday to Friday plan', () {
    // Three weeks from Monday January 5, 2026. Monday to Wednesday are read;
    // today is Tuesday the 13th, so three readings are behind.
    final plan = ReadingPlan(
      id: 'p1',
      title: 'Weekdays',
      description: '',
      durationDays: 19,
      tags: const [],
      schedule: [
        for (var day = 1; day <= 19; day++)
          if ((day - 1) % 7 < 5)
            ReadingPlanDay(
              day: day,
              readings: ['Psalms ${day * 2}', 'Psalms ${day * 2 + 1}'],
            ),
      ],
    );
    final start = DateTime(2026, 1, 5);

    for (final (name, option, size) in [
      for (final size in [_laptop, _tablet, _phone])
        for (final (name, option) in [
          ('Stretch it out', PaceOption.stretch),
          ('Keep the finish', PaceOption.keepFinish),
          ('Set chapters a day', PaceOption.chaptersPerDay),
          ('Begin again', PaceOption.beginAgain),
        ])
          (name, option, size),
    ]) {
      testWidgets('$name at ${size.width.round()}', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await _firestore
            .collection('custom_plans')
            .doc('p1')
            .set({...plan.toJson(), 'userId': 'u1'});
        final progress = UserPlanProgress(
          planId: 'p1',
          userId: 'u1',
          startDate: start,
          completedDays: const [1, 2, 3],
        );
        final saved = _firestore.doc('users/u1/plan_progress/p1');
        await saved.set(progress.toFirestore());
        bool? applied;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.appTheme(AppTheme.designLightScheme),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async => applied = await adjustPersonalPace(
                    context,
                    firestore: _firestore,
                    uid: 'u1',
                    plan: plan,
                    progress: progress,
                    today: DateTime(2026, 1, 13),
                    vibrationService: const _StubVibrationService(),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await _tap(tester, find.text('Open'));
        await _tap(tester, find.text(name));
        // The next days shown on the page.
        final shown = tester.widget<WebDayRows>(find.byType(WebDayRows)).days;
        await _tap(tester, find.text('Use this pace'));
        expect(applied, isTrue);

        final after = ReadingPlan.fromJson(
          (await _firestore.doc('custom_plans/p1').get()).data()!,
        );
        final dates = [
          for (final day in PlanPace.datedPersonalSchedule(
            after,
            UserPlanProgress.fromFirestore(await saved.get()).startDate,
          ))
            day.date,
        ];
        final weekend = dates.where((d) => d.weekday > DateTime.friday);
        if (option == PaceOption.beginAgain) {
          // Known: the gaps between readings are kept, so starting on a
          // Tuesday puts the old Fridays on Saturdays.
          expect(dates.first, DateTime(2026, 1, 13));
          expect(weekend, hasLength(3));
        } else {
          expect(weekend, isEmpty);
          expect(
            shown.where((d) => d.date.startsWith(RegExp('Sat|Sun'))),
            isEmpty,
          );
        }
        expect(
          {for (final day in after.schedule) ...day.readings},
          {for (final day in plan.schedule) ...day.readings},
        );
      });
    }
  });
}
