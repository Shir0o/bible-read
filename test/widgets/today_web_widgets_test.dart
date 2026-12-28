import 'package:bible_read/models/group.dart';
import 'package:bible_read/models/group_call_schedule.dart';
import 'package:bible_read/models/read_through.dart';
import 'package:bible_read/services/group_service.dart';
import 'package:bible_read/theme/app_theme.dart';
import 'package:bible_read/theme/breakpoints.dart';
import 'package:bible_read/widgets/caller_today_card.dart';
import 'package:bible_read/widgets/read_through_celebration.dart';
import 'package:bible_read/widgets/sync_sheet.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/stub_vibration_service.dart';

/// The website's versions of three pieces of Today that the apps show too.
void main() {
  setUp(() => Breakpoints.debugWeb = true);
  tearDown(() => Breakpoints.debugWeb = null);

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    required Size size,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appTheme(AppTheme.designLightScheme),
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          child: child!,
        ),
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  const layouts = [
    (Size(1440, 900), 1.0),
    (Size(1100, 900), 2.0),
    (Size(834, 1112), 1.0),
    (Size(600, 900), 2.0),
    (Size(390, 844), 1.0),
    (Size(320, 640), 2.0),
  ];

  group('the caller card', () {
    for (final (size, textScale) in layouts) {
      testWidgets('copies the edited message and marks people at $size', (
        tester,
      ) async {
        final firestore = FakeFirebaseFirestore();
        final members = firestore.collection('groups/g1/members');
        for (final (uid, name) in [('u2', 'Caller'), ('u3', 'Ada')]) {
          await members.doc(uid).set({
            'uid': uid,
            'name': name,
            'role': 'member',
            'callerCheckIn': uid == 'u3',
          });
        }
        String? copied;
        await pump(
          tester,
          Scaffold(
            body: SingleChildScrollView(
              child: CallerTodayCard(
                group: const Group(id: 'g1', name: 'Study', ownerUid: 'u1'),
                slot: const CallerSlot(
                  time: TimeOfDay(hour: 19, minute: 0),
                  callerUid: 'u2',
                ),
                date: DateTime(2026, 3, 4, 9),
                chapters: const ['John 3'],
                uid: 'u2',
                groupService: GroupService(firestore: firestore),
                vibrationService: StubVibrationService(),
                appLink: 'https://example.test/app',
                onCopy: (text) async => copied = text,
              ),
            ),
          ),
          size: size,
          textScale: textScale,
        );

        await tester.enterText(
          find.byKey(const Key('caller-card-message')),
          'See you at seven',
        );
        final copy = find.byKey(const Key('caller-card-copy'));
        await tester.ensureVisible(copy);
        await tester.tap(copy);
        await tester.pump();
        expect(copied, 'See you at seven');

        // The note that it was copied covers part of a small window.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        final submit = find.byKey(const Key('caller-checkin-submit'));
        FilledButton button() => tester.widget<FilledButton>(
              find.descendant(
                of: submit,
                matching: find.bySubtype<FilledButton>(),
              ),
            );
        expect(button().onPressed, isNull);
        final ada = find.byKey(const Key('caller-checkin-member-u3'));
        await tester.ensureVisible(ada);
        await tester.pumpAndSettle();
        await tester.tap(ada);
        await tester.pumpAndSettle();
        expect(button().onPressed, isNotNull);
      });
    }
  });

  group('the sync question', () {
    for (final (size, textScale) in layouts) {
      testWidgets('answers yes, no or nothing at $size', (tester) async {
        final answers = <bool?>[];
        await pump(
          tester,
          Builder(
            builder: (context) => TextButton(
              onPressed: () async => answers.add(await SyncSheet.show(context)),
              child: const Text('ask'),
            ),
          ),
          size: size,
          textScale: textScale,
        );
        Future<void> answer(Finder button) async {
          await tester.tap(find.text('ask'));
          await tester.pumpAndSettle();
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pumpAndSettle();
        }

        await answer(find.text('Yes, count it as showing up'));
        await answer(find.text('Keep them separate'));
        await answer(find.byTooltip('Close'));
        await tester.tap(find.text('ask'));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(answers, [true, false, null, null]);
      });
    }
  });

  group('the celebration', () {
    ReadThrough row(ReadThroughScope scope, int lap) => ReadThrough(
          id: '${scope.id}_$lap',
          scope: scope,
          completedAt: DateTime(2026, 11, 12),
          source: ReadThroughSource.detected,
          lapNumber: lap,
        );

    for (final (size, textScale) in layouts) {
      testWidgets('shows every book and closes at $size', (tester) async {
        var closed = 0;
        Widget page(List<ReadThrough> completed) => ReadThroughCelebration(
              key: UniqueKey(),
              completed: completed,
              counts: const ReadThroughCounts(oldTestament: 1, newTestament: 3),
              vibrationService: StubVibrationService(),
              onDismiss: () => closed++,
            );
        final keep = find.text('Keep it');

        await pump(
          tester,
          page([row(ReadThroughScope.newTestament, 3)]),
          size: size,
          textScale: textScale,
        );
        expect(find.text('New Testament, lap 3'), findsOneWidget);
        expect(
          find.textContaining('Finished Thursday, November 12.'),
          findsOneWidget,
        );
        expect(find.text('Matt'), findsOneWidget);
        expect(find.text('Rev'), findsOneWidget);
        expect(find.text('Gen'), findsNothing);
        expect(
          find.bySemanticsLabel('All 27 New Testament books read'),
          findsOneWidget,
        );
        await tester.ensureVisible(keep);
        await tester.tap(keep);
        expect(closed, 1);

        await pump(
          tester,
          page([
            row(ReadThroughScope.oldTestament, 1),
            row(ReadThroughScope.wholeBible, 1),
          ]),
          size: size,
          textScale: textScale,
        );
        expect(find.text('Gen'), findsOneWidget);
        expect(find.text('Mal'), findsOneWidget);
        expect(find.text('Matt'), findsNothing);
        expect(
          find.text('The two testaments have paired off.'),
          findsOneWidget,
        );
      });
    }
  });
}
