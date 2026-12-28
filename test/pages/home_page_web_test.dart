import 'package:bible_read/models/group_schedule.dart';
import 'package:bible_read/models/reading_plan.dart';
import 'package:bible_read/pages/create_plan_page.dart';
import 'package:bible_read/pages/home_page.dart';
import 'package:bible_read/pages/plan_detail_page.dart';
import 'package:bible_read/pages/tear_check_in_page.dart';
import 'package:bible_read/services/group_service.dart';
import 'package:bible_read/services/reading_plan_service.dart';
import 'package:bible_read/theme/app_theme.dart';
import 'package:bible_read/theme/breakpoints.dart';
import 'package:bible_read/widgets/today_web.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/stub_vibration_service.dart';

/// Thursday.
final _today = DateTime(2026, 11, 12, 7);

const _sizes = [
  Size(1440, 1400),
  Size(1100, 1400),
  Size(834, 1400),
  Size(600, 1400),
  Size(390, 1400),
  Size(320, 1400),
];

void main() {
  setUp(() => Breakpoints.debugWeb = true);
  tearDown(() => Breakpoints.debugWeb = null);

  late FakeFirebaseFirestore firestore;
  late int circleOpened;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    circleOpened = 0;
  });

  Future<void> answerSyncQuestion({bool counts = true}) =>
      firestore.doc('users/u1/settings/general').set({
        'syncPromptAnswered': true,
        'autoMarkPlanRead': counts,
        'pinnedReadingId': 'plan:p1',
      });

  Future<void> readToday() => firestore
      .doc('users/u1/reading/2026-11-12')
      .set({'read': true, 'timestamp': Timestamp.fromDate(_today)});

  /// Genesis, a chapter for each of [offsets] in days from today; [done] are
  /// the read ones.
  Future<void> seedPlan(List<int> offsets, {Set<int> done = const {}}) async {
    final first = offsets.first;
    final plan = ReadingPlan(
      id: 'p1',
      title: 'Genesis Plan',
      description: '',
      durationDays: offsets.last - first + 1,
      tags: const [],
      schedule: [
        for (final (i, offset) in offsets.indexed)
          ReadingPlanDay(
            day: offset - first + 1,
            readings: ['Genesis ${i + 1}'],
          ),
      ],
    );
    await firestore.doc('custom_plans/p1').set({
      ...plan.toJson(),
      'userId': 'u1',
    });
    await ReadingPlanService(firestore: firestore).startPlan(
      'u1',
      'p1',
      startDate: DateTime(2026, 11, 12 + first),
    );
    await firestore.doc('users/u1/plan_progress/p1').update({
      'completedDays': [for (final offset in done) offset - first + 1],
    });
  }

  Future<void> seedGroup() async {
    final service = GroupService(firestore: firestore);
    final id = await service.createGroup(ownerUid: 'naomi', name: 'Dawn');
    final group = firestore.doc('groups/$id');
    for (final (uid, name) in [('u1', 'Sam'), ('naomi', 'Naomi Ito')]) {
      await group.collection('members').doc(uid).set({
        'uid': uid,
        'name': name,
        'role': uid == 'u1' ? 'member' : 'owner',
        'joinedAt': Timestamp.fromDate(_today),
      });
    }
    await group.collection('schedule').doc('2026-11-12').set(
          GroupSchedule(
            date: DateTime(2026, 11, 12),
            chapters: const ['Luke 14'],
          ).toFirestore(),
        );
    await group
        .collection('progress')
        .doc('2026-11-12')
        .collection('entries')
        .doc('naomi')
        .set({
      'uid': 'naomi',
      'groupId': id,
      'dateId': '2026-11-12',
      'count': 1,
      'done': true,
    });
  }

  Future<void> pumpHome(
    WidgetTester tester, {
    Size size = const Size(1440, 1400),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appTheme(AppTheme.designLightScheme)
            .copyWith(splashFactory: NoSplash.splashFactory),
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          child: child!,
        ),
        home: HomePage(
          // A new page for every call.
          key: UniqueKey(),
          firestore: firestore,
          auth: MockFirebaseAuth(
            signedIn: true,
            mockUser: MockUser(uid: 'u1', displayName: 'Sam'),
          ),
          vibrationService: StubVibrationService(),
          dateProvider: () => _today,
          onOpenCommunity: () => circleOpened++,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<int> completedDays(DocumentSnapshot<Map<String, dynamic>> doc) =>
      (doc.data()!['completedDays'] as List).cast<int>();

  group('every state fits every width', () {
    Future<void> check(WidgetTester tester, String text) async {
      for (final size in _sizes) {
        await pumpHome(tester, size: size);
        expect(find.text(text), findsWidgets, reason: '$size');
      }
      await pumpHome(tester, size: const Size(390, 1400), textScale: 2);
      await pumpHome(tester, size: const Size(1100, 1400), textScale: 2);
    }

    testWidgets('a reading', (tester) async {
      await answerSyncQuestion();
      await readToday();
      await seedPlan([-2, -1, 0, 1], done: {-2});
      await seedGroup();
      await check(tester, 'Mark as read');
    });

    testWidgets('a rest day', (tester) async {
      await answerSyncQuestion();
      await readToday();
      await seedPlan([-2, -1, 1], done: {-2, -1});
      await check(tester, 'Rest day');
      expect(
        find.text('Nothing planned today. Next is Genesis 3, tomorrow.'),
        findsOneWidget,
      );
      // Today is already read.
      expect(find.text('Show up today'), findsNothing);
    });

    testWidgets('an ended plan', (tester) async {
      await answerSyncQuestion();
      await readToday();
      await seedPlan([-9, -8, -7], done: {-9});
      await check(tester, 'Finish at your pace');
    });

    testWidgets('no plan yet', (tester) async {
      await readToday();
      await check(tester, 'Start a reading plan');
    });
  });

  testWidgets('the columns line up on a laptop', (tester) async {
    await answerSyncQuestion();
    await readToday();
    await seedPlan([-2, -1, 0, 1], done: {-2});
    await seedGroup();
    await pumpHome(tester);

    final hero = tester.getRect(find.byType(TodayHero));
    final week = tester.getRect(find.byType(TodayList));
    final rows = [
      for (final row in find.byType(TodayRow).evaluate())
        tester.getRect(find.byWidget(row.widget)),
    ];
    expect(rows, hasLength(3));
    expect((hero.top, hero.bottom), (week.top, week.bottom));
    expect((rows[0].left, rows[1].right), (hero.left, hero.right));
    expect((rows[2].left, rows[2].right), (week.left, week.right));
    expect({for (final row in rows) (row.top, row.bottom)}, hasLength(1));
    expect(tester.getTopLeft(find.text('Good morning')).dx, hero.left);
  });

  testWidgets('marks the reading at once and Undo takes it back', (
    tester,
  ) async {
    await answerSyncQuestion(counts: false);
    await readToday();
    await seedPlan([-1, 0, 1], done: {-1});
    await pumpHome(tester);
    final progress = firestore.doc('users/u1/plan_progress/p1');

    await tester.tap(find.text('Mark as read'));
    await tester.pump();
    expect(find.text('Mark as read'), findsNothing);
    expect(find.text('2 of 3 read'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(completedDays(await progress.get()), [1, 2]);

    // After the toast, the card's own Undo still works.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Mark as read'), findsOneWidget);
    expect(completedDays(await progress.get()), [1]);
  });

  testWidgets('the cards open the schedule and the Circle tab', (tester) async {
    await answerSyncQuestion();
    await readToday();
    await seedPlan([-1, 0, 1]);
    await seedGroup();
    await pumpHome(tester);

    expect(find.text('You, Naomi'), findsNothing);
    expect(find.text('You and Naomi'), findsOneWidget);
    await tester.tap(find.text('2 read today'));
    expect(circleOpened, 1);

    await tester.tap(find.text('1 reading behind'));
    await tester.pumpAndSettle();
    expect(find.byType(PlanDetailPage), findsOneWidget);
  });

  testWidgets('a starting point opens a new plan with it chosen', (
    tester,
  ) async {
    await readToday();
    await pumpHome(tester);
    await tester.tap(find.text('The Gospels'));
    await tester.pumpAndSettle();
    final page = tester.widget<CreatePlanPage>(find.byType(CreatePlanPage));
    expect(page.initialBooks, ['Matthew', 'Mark', 'Luke', 'John']);
    expect(page.initialLengthDays, 30);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the check-in opens by itself and saves', (tester) async {
    await answerSyncQuestion();
    await seedPlan([0, 1]);
    await pumpHome(tester);
    expect(find.byType(TearCheckInPage), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('I read today'));
    await tester.pumpAndSettle();
    final today = firestore.doc('users/u1/reading/2026-11-12');
    expect((await today.get()).data()?['read'], isTrue);

    await tester.tap(find.text('Undo').last);
    await tester.pumpAndSettle();
    expect((await today.get()).data()?['read'], isNot(true));
    await tester.tap(find.text('Not yet'));
    await tester.pumpAndSettle();
    expect(find.byType(TearCheckInPage), findsNothing);
  });

  testWidgets('the check-in does not open over an invite', (tester) async {
    // As on the website: the tabs' own navigator inside the root one.
    final root = GlobalKey<NavigatorState>();
    tester.view.physicalSize = const Size(1440, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: root,
        theme: AppTheme.appTheme(AppTheme.designLightScheme),
        home: Navigator(
          onGenerateRoute: (_) => MaterialPageRoute(
            builder: (_) => HomePage(
              firestore: firestore,
              auth: MockFirebaseAuth(
                signedIn: true,
                mockUser: MockUser(uid: 'u1'),
              ),
              vibrationService: StubVibrationService(),
              dateProvider: () => _today,
            ),
          ),
        ),
      ),
    );
    root.currentState!
        .push(MaterialPageRoute<void>(builder: (_) => const Text('Invite')))
        .ignore();
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Invite'), findsOneWidget);
    expect(find.byType(TearCheckInPage, skipOffstage: false), findsNothing);
  });
}
