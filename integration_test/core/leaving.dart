// Leaving an account is complete: signing out shows Welcome again, switching
// readers shows nothing of the last one, and deleting an account removes its
// data (handing owned Groups to another member) and returns to Welcome.
import 'package:bible_read/services/group_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'opens.dart';
import 'support.dart';

const readerAName = 'Avery Sample';
const readerAEmail = 'avery.sample@example.com';
const readerBName = 'Blake Sample';
const readerBEmail = 'blake.sample@example.com';
const readerBUid = 'reader-b';

const planTitle = 'Sample plan';
const groupName = 'Sample group';

String dateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String monthKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}';

MockUser readerAUser() => MockUser(
      uid: sampleUid,
      email: readerAEmail,
      displayName: readerAName,
      photoURL: '',
    );

MockUser readerBUser() => MockUser(
      uid: readerBUid,
      email: readerBEmail,
      displayName: readerBName,
      photoURL: '',
    );

/// A stand-in reader whose account deletion can either succeed (and sign out,
/// as Firebase does) or fail with a chosen error.
// ignore: must_be_immutable
class _TestUser extends MockUser {
  _TestUser({
    required String uid,
    required String email,
    required String displayName,
    required this.onDelete,
  }) : super(
          uid: uid,
          email: email,
          displayName: displayName,
          photoURL: '',
        );

  final Future<void> Function() onDelete;

  @override
  Future<void> delete() => onDelete();
}

Future<void> _seedReading(String uid, String name, DateTime now) async {
  await firestore.collection('users').doc(uid).set({'name': name});
  await firestore
      .collection('users')
      .doc(uid)
      .collection('reading')
      .doc(dateKey(now))
      .set({'read': true});
  await firestore
      .collection('users')
      .doc(uid)
      .collection('summary')
      .doc('data')
      .set({
    'streak': 1,
    'totalReadDays': 1,
    'pastWeekReadDates': [dateKey(now)],
    'pastMonthReadDates': [dateKey(now)],
    'graceCreditsMonth': monthKey(now),
    'graceCreditsAvailable': 2,
    'graceCreditsUsed': 0,
  });
}

Future<void> _seedReaderA(DateTime now) async {
  await _seedReading(sampleUid, readerAName, now);
  await seedPlan(sampleUid, now);
  await seedGroup(sampleUid, now);
}

Future<void> _signInFromWelcome(
  WidgetTester tester, {
  required MockUser user,
}) async {
  auth.mockUser = user;
  await tap(tester, find.text('I already have an account'));
  await waitFor(tester, find.byKey(const Key('loginEmailField')));
  await tester.enterText(
    find.byKey(const Key('loginEmailField')),
    user.email ?? '',
  );
  await tester.enterText(
    find.byKey(const Key('loginPasswordField')),
    'sample',
  );
  await tap(tester, find.text('Log in'));
}

Future<void> _openMenu(WidgetTester tester) async {
  await tap(tester, find.bySemanticsLabel('Open menu'));
  await waitFor(tester, find.text('Settings'));
}

Future<void> _openSettings(WidgetTester tester) async {
  await _openMenu(tester);
  await tap(tester, find.text('Settings'));
  await waitFor(tester, find.text('Sign out'));
}

Future<void> _signOut(WidgetTester tester) async {
  await _openSettings(tester);
  await tap(tester, find.text('Sign out'));
  await waitFor(tester, find.text('Start Reading'));
}

Future<void> _deleteAccount(WidgetTester tester) async {
  await _openSettings(tester);
  await tap(tester, find.text('Delete account'));
  await waitFor(tester, find.text('Delete account?'));
  await tap(tester, find.text('Delete'));
}

/// Closes every Check-in on the stack. Switching accounts can leave the
/// rebuilt shell and the shell it replaced both opening one.
Future<void> _dismissCheckIns(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    final dismiss = find.bySemanticsLabel('Dismiss check-in');
    if (dismiss.evaluate().isEmpty) break;
    await tap(tester, dismiss);
    await tester.pump(const Duration(milliseconds: 300));
  }
  expect(find.text('Did you read today?'), findsNothing);
}

void _expectWelcomeOnly(WidgetTester tester) {
  expect(find.text('Start Reading'), findsOneWidget);
  for (final tab in ['Today', 'Circle', 'Path']) {
    expect(find.text(tab), findsNothing, reason: '$tab is still reachable');
  }
}

void _expectNoReaderAData() {
  for (final text in [
    planTitle,
    groupName,
    '$groupName · together',
    readerAName,
    '1-day streak',
    '1 of 7 read',
    '1 day',
  ]) {
    expect(find.text(text), findsNothing, reason: '"$text" is still showing');
  }
}

void leavingTests() {
  testWidgets('signing out returns to Welcome and closes the tabs', (
    tester,
  ) async {
    final now = DateTime.now();
    start(signedIn: true);
    auth.mockUser = readerAUser();
    await _seedReading(sampleUid, readerAName, now);
    await firestore
        .collection('users')
        .doc(sampleUid)
        .collection('private')
        .doc('profile')
        .set({'fcmToken': 'token-a'});
    await tester.pumpWidget(MaterialApp(home: mainPage()));
    await waitFor(tester, find.bySemanticsLabel('Open menu'));

    await _signOut(tester);

    _expectWelcomeOnly(tester);
    expect(auth.currentUser, isNull);
    final profile = await firestore
        .collection('users')
        .doc(sampleUid)
        .collection('private')
        .doc('profile')
        .get();
    expect(profile.data()?['fcmToken'], isNull);
  });

  testWidgets('switching accounts leaves nothing of the last reader behind', (
    tester,
  ) async {
    final now = DateTime.now();
    start(signedIn: true);
    auth.mockUser = readerAUser();
    await _seedReaderA(now);
    await tester.pumpWidget(MaterialApp(home: mainPage()));
    await expectLoaded(tester, 'Today', find.text(planTitle));

    await _openMenu(tester);
    expect(find.text(readerAName), findsOneWidget);
    expect(find.text('1-day streak'), findsOneWidget);
    await tap(tester, find.text('Settings'));
    await waitFor(tester, find.text('Sign out'));
    await tap(tester, find.text('Sign out'));
    await waitFor(tester, find.text('Start Reading'));
    _expectWelcomeOnly(tester);

    await _signInFromWelcome(tester, user: readerBUser());

    // B hasn't read today, so the Check-in opens by itself on Today.
    await waitFor(tester, find.text('Did you read today?'));
    await _dismissCheckIns(tester);
    await expectLoaded(tester, 'Today', find.text('Start a reading plan'));
    _expectNoReaderAData();

    await tap(tester, find.text('Circle'));
    await expectLoaded(tester, 'Circle', find.text('No one here yet'));
    _expectNoReaderAData();

    await tap(tester, find.text('Path'));
    await expectLoaded(tester, 'Path', find.text('No active plans yet'));
    _expectNoReaderAData();

    await _openMenu(tester);
    expect(find.text(readerBName), findsOneWidget);
    expect(find.text('Keep showing up.'), findsOneWidget);
    expect(find.text(readerAName), findsNothing);
    expect(find.text('1-day streak'), findsNothing);
  });

  testWidgets('signing back in as the same reader shows everything again', (
    tester,
  ) async {
    final now = DateTime.now();
    start(signedIn: true);
    auth.mockUser = readerAUser();
    await _seedReaderA(now);
    await tester.pumpWidget(MaterialApp(home: mainPage()));
    await expectLoaded(tester, 'Today', find.text(planTitle));

    await _signOut(tester);
    _expectWelcomeOnly(tester);

    await _signInFromWelcome(tester, user: readerAUser());

    // A has already read today, so no Check-in opens; the mark is still there.
    await expectLoaded(tester, 'Today', find.text(planTitle));
    expect(find.text('Did you read today?'), findsNothing);
    expect(find.byKey(const ValueKey('sun_mark_check')), findsOneWidget);
    expect(find.text('$groupName · together'), findsWidgets);

    await tap(tester, find.text('Circle'));
    await expectLoaded(tester, 'Circle', find.text(groupName));
    await tap(tester, find.text('Path'));
    final pathPlans = find.byKey(const Key('path-plans'));
    await expectLoaded(
      tester,
      'Path',
      find.descendant(of: pathPlans, matching: find.text(planTitle)),
    );
    expect(
      find.descendant(of: pathPlans, matching: find.text(groupName)),
      findsWidgets,
    );

    final reading = await firestore
        .collection('users')
        .doc(sampleUid)
        .collection('reading')
        .doc(dateKey(now))
        .get();
    expect(reading.data()?['read'], isTrue);
    final progress = await firestore
        .collection('users')
        .doc(sampleUid)
        .collection('plan_progress')
        .doc('sample-plan')
        .get();
    expect(progress.exists, isTrue);
  });

  testWidgets('deleting an account asks first and cancelling changes nothing', (
    tester,
  ) async {
    final now = DateTime.now();
    start(signedIn: true);
    auth.mockUser = readerAUser();
    await _seedReaderA(now);
    await tester.pumpWidget(MaterialApp(home: mainPage()));
    await expectLoaded(tester, 'Today', find.text(planTitle));

    await _openSettings(tester);
    await tap(tester, find.text('Delete account'));
    await waitFor(tester, find.text('Delete account?'));
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);

    // Nothing is gone while the dialog is waiting for an answer.
    expect(
      (await firestore.collection('users').doc(sampleUid).get()).exists,
      isTrue,
    );
    expect(
      (await firestore.collection('custom_plans').doc('sample-plan').get())
          .exists,
      isTrue,
    );

    await tap(tester, find.text('Cancel'));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Delete account?'), findsNothing);
    expect(find.text('Sign out'), findsOneWidget);
    expect(auth.currentUser?.uid, sampleUid);
    expect(
      (await firestore.collection('users').doc(sampleUid).get()).exists,
      isTrue,
    );
    expect(
      (await firestore
              .collection('users')
              .doc(sampleUid)
              .collection('reading')
              .doc(dateKey(now))
              .get())
          .exists,
      isTrue,
    );
    expect(
      (await firestore
              .collection('users')
              .doc(sampleUid)
              .collection('plan_progress')
              .doc('sample-plan')
              .get())
          .exists,
      isTrue,
    );
    expect(
      (await firestore.collection('custom_plans').doc('sample-plan').get())
          .exists,
      isTrue,
    );
    final groups = await firestore
        .collection('groups')
        .where('ownerUid', isEqualTo: sampleUid)
        .get();
    expect(groups.docs, isNotEmpty);
  });

  testWidgets('deleting an account removes the reader and returns to Welcome',
      (tester) async {
    final now = DateTime.now();
    start(signedIn: true);
    final deletionAuth = auth;
    final deletingUser = _TestUser(
      uid: sampleUid,
      email: readerAEmail,
      displayName: readerAName,
      onDelete: () async {
        await deletionAuth.signOut();
      },
    );
    auth.mockUser = deletingUser;
    await _seedReaderA(now);
    await firestore
        .collection('custom_plans')
        .doc('other-plan')
        .set({'userId': readerBUid, 'title': 'Other plan'});
    await _seedReading(readerBUid, readerBName, now);

    final groups = GroupService(firestore: firestore);
    final sharedId = await groups.createGroup(
      ownerUid: sampleUid,
      name: 'Shared group',
    );
    await groups.joinGroupDirectly(
      groupId: sharedId,
      uid: readerBUid,
      name: readerBName,
    );
    final soloId = await groups.createGroup(
      ownerUid: sampleUid,
      name: 'Solo group',
    );

    await tester.pumpWidget(MaterialApp(home: mainPage()));
    await expectLoaded(tester, 'Today', find.text(planTitle));

    await _deleteAccount(tester);

    await waitFor(tester, find.text('Account deleted successfully'));
    await waitFor(tester, find.text('Start Reading'));
    _expectWelcomeOnly(tester);
    expect(auth.currentUser, isNull);

    expect(
      (await firestore
              .collection('users')
              .doc(sampleUid)
              .collection('reading')
              .doc(dateKey(now))
              .get())
          .exists,
      isFalse,
    );
    expect(
      (await firestore
              .collection('users')
              .doc(sampleUid)
              .collection('plan_progress')
              .doc('sample-plan')
              .get())
          .exists,
      isFalse,
    );
    expect(
      (await firestore.collection('custom_plans').doc('sample-plan').get())
          .exists,
      isFalse,
    );

    // A's Group with another member stays, with that member as owner.
    final shared = await firestore.collection('groups').doc(sharedId).get();
    expect(shared.exists, isTrue);
    expect(shared.data()?['ownerUid'], readerBUid);
    expect(shared.data()?['memberCount'], 1);
    expect(
      (await firestore
              .collection('groups')
              .doc(sharedId)
              .collection('members')
              .doc(sampleUid)
              .get())
          .exists,
      isFalse,
    );
    final newOwner = await firestore
        .collection('groups')
        .doc(sharedId)
        .collection('members')
        .doc(readerBUid)
        .get();
    expect(newOwner.data()?['role'], 'owner');

    // A's Group with nobody else is gone.
    expect(
      (await firestore.collection('groups').doc(soloId).get()).exists,
      isFalse,
    );

    // The other reader's data is untouched.
    expect(
      (await firestore.collection('users').doc(readerBUid).get()).exists,
      isTrue,
    );
    final bReading = await firestore
        .collection('users')
        .doc(readerBUid)
        .collection('reading')
        .doc(dateKey(now))
        .get();
    expect(bReading.data()?['read'], isTrue);
    expect(
      (await firestore.collection('custom_plans').doc('other-plan').get())
          .exists,
      isTrue,
    );
  });

  testWidgets('deleting an account needs a recent sign-in', (tester) async {
    final now = DateTime.now();
    start(signedIn: true);
    auth.mockUser = _TestUser(
      uid: sampleUid,
      email: readerAEmail,
      displayName: readerAName,
      onDelete: () async {
        throw FirebaseAuthException(
          code: 'requires-recent-login',
          message: 'Please sign in again.',
        );
      },
    );
    await _seedReading(sampleUid, readerAName, now);
    await tester.pumpWidget(MaterialApp(home: mainPage()));
    await waitFor(tester, find.bySemanticsLabel('Open menu'));

    await _deleteAccount(tester);

    await waitFor(
      tester,
      find.text(
        'Please sign out and sign in again before deleting your account for '
        'security.',
      ),
    );
    expect(find.text('Sign out'), findsOneWidget);
    expect(auth.currentUser?.uid, sampleUid);
  });
}
