// The features a release can't go out without: signing in, marking today's
// reading, and starting a group. Moved from core_features_test.dart without
// weakening any assertion.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void signInTests() {
  // The first screen after signing in.
  final checkIn = find.text('Did you read today?');

  testWidgets('sign in with email', (tester) async {
    start(signedIn: false);
    await openLogin(tester);
    await waitFor(tester, find.byKey(const Key('loginEmailField')));
    await tester.enterText(
      find.byKey(const Key('loginEmailField')),
      'alex.sample@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('loginPasswordField')),
      'sample',
    );
    await tap(tester, find.text('Log in'));

    await waitFor(tester, checkIn);
    expect(auth.currentUser, isNotNull);
  });

  testWidgets('sign in with Google', (tester) async {
    start(signedIn: false);
    await openLogin(tester);
    await tap(tester, find.text('Continue with Google'));

    await waitFor(tester, checkIn);
    expect(auth.currentUser, isNotNull);
  });

  testWidgets("mark today's reading", (tester) async {
    start(signedIn: true);
    await tester.pumpWidget(MaterialApp(home: mainPage()));
    await waitFor(tester, checkIn);
    await tap(tester, find.text('I READ'));
    await waitFor(tester, find.text('Thank you for being here'));

    final days = await firestore
        .collection('users')
        .doc('u1')
        .collection('reading')
        .get();
    expect(days.docs.single.data()['read'], isTrue);
  });

  testWidgets('start a group', (tester) async {
    start(signedIn: true);
    await tester.pumpWidget(MaterialApp(home: mainPage()));
    await tap(tester, find.bySemanticsLabel('Dismiss check-in'));
    await tap(tester, find.text('Circle'));
    await tap(tester, find.text('Create a group'));
    await waitFor(tester, find.byKey(const Key('create_plan_title')));
    await tester.enterText(
      find.byKey(const Key('create_plan_title')),
      'Sample group',
    );
    await tap(tester, find.text('Start group plan'));
    await waitFor(tester, find.text('Done'));

    final group = (await firestore.collection('groups').get()).docs.single;
    expect(group.data()['name'], 'Sample group');
    expect(group.data()['ownerUid'], 'u1');
    expect(
      (await group.reference.collection('schedule').get()).docs,
      isNotEmpty,
    );
  });
}
