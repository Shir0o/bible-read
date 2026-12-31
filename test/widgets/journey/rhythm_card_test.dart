import 'package:bible_read/l10n/app_localizations.dart';
import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/theme/app_theme.dart';
import 'package:bible_read/theme/breakpoints.dart';
import 'package:bible_read/widgets/journey/rhythm_card.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  final now = DateTime(2026, 12, 31, 22);
  const evening = TimeOfDay(hour: 21, minute: 0);
  const morning = TimeOfDay(hour: 7, minute: 0);

  setUp(() {
    firestore = FakeFirebaseFirestore();
    ErrorLogger.muteForTest = true;
  });
  tearDown(() {
    ErrorLogger.muteForTest = false;
    Breakpoints.debugWeb = null;
  });

  /// Marks the last [days] days, each at one of [hours] in turn.
  Future<void> seed(int days, {List<int> hours = const [21]}) async {
    for (var i = 0; i < days; i++) {
      final day = DateTime(2026, 12, 31 - i);
      await firestore
          .collection('users')
          .doc('u1')
          .collection('reading')
          .doc(day.toIso8601String().substring(0, 10))
          .set({
        'read': true,
        'readAt': Timestamp.fromDate(
          DateTime(2026, 12, 31 - i, hours[i % hours.length], 15),
        ),
      });
    }
  }

  Future<List<DailyReminder>> pumpCard(
    WidgetTester tester, {
    DailyReminder reminder = (enabled: true, time: morning),
    bool saveFails = false,
    bool signedIn = true,
    Locale locale = const Locale('en'),
  }) async {
    final saved = <DailyReminder>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appTheme(AppTheme.seededColorScheme(Brightness.light)),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: RhythmCard(
              title: const Text('Rhythm'),
              firestore: firestore,
              auth: MockFirebaseAuth(
                mockUser: MockUser(uid: 'u1'),
                signedIn: signedIn,
              ),
              loading: false,
              readDates: const {},
              now: now,
              loadReminder: () async => reminder,
              saveReminder: (next) async {
                if (saveFails) throw StateError('no permission');
                saved.add(next);
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 1200));
    return saved;
  }

  testWidgets('shows the usual time, the week and the best month', (
    tester,
  ) async {
    await seed(40);
    await pumpCard(tester);

    expect(find.text('Around 9:15 PM'), findsOneWidget);
    expect(find.text('Every day'), findsOneWidget);
    expect(find.text('31 days in December'), findsOneWidget);
    expect(find.text('Your personal best month so far'), findsOneWidget);
  });

  testWidgets('moves the reminder to just before the usual time, with undo', (
    tester,
  ) async {
    await seed(10);
    final saved = await pumpCard(tester);
    expect(find.text('Your reminder comes at 7:00 AM.'), findsOneWidget);

    await tester.ensureVisible(find.text('Move it to 9:00 PM'));
    await tester.tap(find.text('Move it to 9:00 PM'));
    await tester.pumpAndSettle();
    expect(find.text('Your reminder now comes at 9:00 PM.'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Your reminder comes at 7:00 AM.'), findsOneWidget);
    expect(saved, [
      (enabled: true, time: evening),
      (enabled: true, time: morning),
    ]);
  });

  testWidgets('offers a reminder when it is off', (tester) async {
    await seed(10);
    final saved = await pumpCard(
      tester,
      reminder: (enabled: false, time: morning),
    );

    await tester.ensureVisible(find.text('Remind me at 9:00 PM'));
    await tester.tap(find.text('Remind me at 9:00 PM'));
    await tester.pumpAndSettle();
    expect(saved, [(enabled: true, time: evening)]);
  });

  testWidgets('offers nothing when the reminder already comes in time', (
    tester,
  ) async {
    await seed(10);
    await pumpCard(tester, reminder: (enabled: true, time: evening));

    expect(find.text('Your reminder comes at 9:00 PM.'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('puts the reminder back when it cannot be saved', (tester) async {
    await seed(10);
    await pumpCard(tester, saveFails: true);

    await tester.ensureVisible(find.text('Move it to 9:00 PM'));
    await tester.tap(find.text('Move it to 9:00 PM'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Move it to 9:00 PM'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('points to the phone app for reminders on the website', (
    tester,
  ) async {
    Breakpoints.debugWeb = true;
    await seed(10);
    await pumpCard(tester);

    expect(
      find.text('Reminders are set in the phone app. 9:00 PM would suit you.'),
      findsOneWidget,
    );
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('names no usual time when readings are spread out', (
    tester,
  ) async {
    await seed(12, hours: [6, 12, 21]);
    await pumpCard(tester);

    expect(find.text('Different times of day'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('counts the days during the first week', (tester) async {
    await seed(3);
    await pumpCard(tester);

    expect(find.text('3 days in'), findsOneWidget);
    expect(
      find.text('Your usual time will show here after a week of reading.'),
      findsOneWidget,
    );
    expect(find.text('Every day'), findsNothing);
  });

  testWidgets('is left out, title included, without a reader', (tester) async {
    await pumpCard(tester, signedIn: false);

    expect(find.text('Rhythm'), findsNothing);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await seed(40);
    await pumpCard(tester, locale: const Locale('es'));

    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  });
}
