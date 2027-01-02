// The app opens on real content for everyone: no crash, no blank screen, no
// endless loading. Signed out, a new reader, a reader with a Plan and a Group,
// and a Guest reader.
import 'package:bible_read/models/group_schedule.dart';
import 'package:bible_read/models/reading_plan.dart';
import 'package:bible_read/services/group_service.dart';
import 'package:bible_read/services/reading_plan_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

/// Waits up to 20 seconds for [tab] to show [content], with no skeleton or
/// loading spinner left. Any failure names the tab it happened on.
Future<void> expectLoaded(
  WidgetTester tester,
  String tab,
  Finder content,
) async {
  final skeleton = find.byKey(const ValueKey('skeleton'));
  final spinner = find.byType(CircularProgressIndicator);
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  Object? failure;

  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 100));
    failure = tester.takeException();
    if (failure != null) break;
    if (content.evaluate().isNotEmpty &&
        skeleton.evaluate().isEmpty &&
        spinner.evaluate().isEmpty) {
      break;
    }
  }
  failure ??= tester.takeException();

  expect(failure, isNull, reason: '$tab tab threw: $failure');
  expect(
    content,
    findsWidgets,
    reason: '$tab tab did not show its content within 20 seconds',
  );
  expect(
    skeleton,
    findsNothing,
    reason: '$tab tab still shows a skeleton',
  );
  expect(
    spinner,
    findsNothing,
    reason: '$tab tab still shows a loading spinner',
  );
  await tester.pump(const Duration(milliseconds: 500));
  expect(tester.takeException(), isNull,
      reason: '$tab tab threw after loading');
}

Future<void> seedPlan(String uid, DateTime now) async {
  const plan = ReadingPlan(
    id: 'sample-plan',
    title: 'Sample plan',
    description: 'A sample plan for the core check.',
    durationDays: 7,
    tags: [],
    schedule: [
      ReadingPlanDay(day: 1, readings: ['Genesis 1']),
      ReadingPlanDay(day: 2, readings: ['Genesis 2']),
      ReadingPlanDay(day: 3, readings: ['Genesis 3']),
      ReadingPlanDay(day: 4, readings: ['Genesis 4']),
      ReadingPlanDay(day: 5, readings: ['Genesis 5']),
      ReadingPlanDay(day: 6, readings: ['Genesis 6']),
      ReadingPlanDay(day: 7, readings: ['Genesis 7']),
    ],
  );
  await firestore.collection('custom_plans').doc(plan.id).set({
    ...plan.toJson(),
    'userId': uid,
  });
  await ReadingPlanService(firestore: firestore)
      .startPlan(uid, plan.id, startDate: now);
}

Future<void> seedGroup(String uid, DateTime now) async {
  final groups = GroupService(firestore: firestore);
  final groupId = await groups.createGroup(
    ownerUid: uid,
    name: 'Sample group',
  );
  await groups.updateSchedule(
    groupId: groupId,
    schedule: GroupSchedule(
      date: DateTime(now.year, now.month, now.day),
      chapters: const ['Genesis 1'],
    ),
  );
}

void opensTests() {
  testWidgets('signed out, the Welcome screen offers Start Reading', (
    tester,
  ) async {
    start(signedIn: false);
    await tester.pumpWidget(MaterialApp(home: mainPage()));
    await waitFor(tester, find.text('Start Reading'));

    expect(find.text('Start Reading'), findsOneWidget);
    expect(find.text('I already have an account'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Welcome screen threw');
  });

  testWidgets('a reader with a Plan and a Group sees content on every tab', (
    tester,
  ) async {
    start(signedIn: true);
    final now = DateTime.now();
    await seedPlan(sampleUid, now);
    await seedGroup(sampleUid, now);
    await tester.pumpWidget(MaterialApp(home: mainPage()));

    // The day's Check-in opens by itself on Today; close it first.
    await tap(tester, find.bySemanticsLabel('Dismiss check-in'));

    await expectLoaded(tester, 'Today', find.text('Sample plan'));
    expect(
      find.text('Sample group · together'),
      findsWidgets,
      reason: 'Today tab did not show the shared plan',
    );

    await tap(tester, find.text('Circle'));
    await expectLoaded(tester, 'Circle', find.text('Sample group'));

    await tap(tester, find.text('Path'));
    final pathPlans = find.byKey(const Key('path-plans'));
    await expectLoaded(
      tester,
      'Path',
      find.descendant(of: pathPlans, matching: find.text('Sample plan')),
    );
    expect(
      find.descendant(of: pathPlans, matching: find.text('Sample group')),
      findsWidgets,
      reason: 'Path tab did not show the shared plan',
    );
  });

  testWidgets('a new reader sees the empty state on every tab', (
    tester,
  ) async {
    start(signedIn: true);
    await tester.pumpWidget(MaterialApp(home: mainPage()));
    await tap(tester, find.bySemanticsLabel('Dismiss check-in'));

    await expectLoaded(tester, 'Today', find.text('Start a reading plan'));

    await tap(tester, find.text('Circle'));
    await expectLoaded(tester, 'Circle', find.text('No one here yet'));

    await tap(tester, find.text('Path'));
    await expectLoaded(tester, 'Path', find.text('No active plans yet'));
  });

  testWidgets('a guest reaches Today', (tester) async {
    start(signedIn: false, guest: true);
    await tester.pumpWidget(MaterialApp(home: mainPage()));
    await waitFor(tester, find.text('Start Reading'));
    await tap(tester, find.text('Start Reading'));

    // Signing in anonymously opens Today, with its Check-in on top.
    await tap(tester, find.bySemanticsLabel('Dismiss check-in'));
    await expectLoaded(
        tester, 'Today (guest)', find.text('Start a reading plan'));

    expect(auth.currentUser, isNotNull);
    expect(auth.currentUser?.isAnonymous, isTrue);
    expect(find.text('Start Reading'), findsNothing);
  });
}
