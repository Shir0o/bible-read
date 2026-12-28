import 'package:bible_read/pages/tear_check_in_page.dart';
import 'package:bible_read/theme/app_theme.dart';
import 'package:bible_read/theme/breakpoints.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => Breakpoints.debugWeb = true);
  tearDown(() => Breakpoints.debugWeb = null);

  late List<bool> writes;
  late int closed;

  Future<void> show(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
    bool readToday = false,
    bool saves = true,
    bool reducedMotion = false,
    double textScale = 1,
  }) async {
    writes = [];
    closed = 0;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appTheme(AppTheme.designLightScheme),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: reducedMotion,
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: TearCheckInPage(
          date: DateTime(2026, 11, 12),
          readToday: readToday,
          totalDays: readToday ? 24 : 23,
          readDates: {DateTime(2026, 11, 10), DateTime(2026, 11, 11)},
          otherReaders: 4,
          onSetRead: (read) async {
            writes.add(read);
            return saves;
          },
          onClose: () => closed++,
        ),
      ),
    );
    await tester.pump();
  }

  Finder page() => find.bySemanticsLabel('I read today');

  testWidgets(
    'the buttons keep their height on a computer',
    (tester) async {
      await show(tester, readToday: true, reducedMotion: true);
      for (final label in ['Done', 'Undo']) {
        final box = find.descendant(
          of: find.ancestor(
            of: find.text(label),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
          matching: find.byType(Material),
        );
        expect(tester.getSize(box).height, greaterThanOrEqualTo(44));
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  for (final size in const [
    Size(1440, 900),
    Size(1100, 700),
    Size(834, 1112),
    Size(600, 900),
    Size(390, 844),
    Size(320, 640),
  ]) {
    testWidgets('tears off, counts the day and can be undone at $size', (
      tester,
    ) async {
      await show(tester, size: size);
      expect(find.text('Did you read today?'), findsOneWidget);
      expect(find.text('Thursday'), findsOneWidget);

      await tester.tap(page());
      await tester.pumpAndSettle();
      expect(writes, [true]);
      expect(find.text('24'), findsOneWidget);
      expect(find.text('You and four others read today.'), findsOneWidget);
      expect(page(), findsNothing);
      if (size.width < 1100) {
        for (final text in ['24', 'Thank you for being here']) {
          expect(
            tester.getCenter(find.text(text)).dx,
            moreOrLessEquals(size.width / 2, epsilon: 4),
          );
        }
      }
      expect(find.bySemanticsLabel('November 12, shown up'), findsOneWidget);

      await tester.ensureVisible(find.text('Undo'));
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(writes, [true, false]);
      expect(page(), findsOneWidget);
    });
  }

  testWidgets('fits large text', (tester) async {
    await show(tester, size: const Size(390, 844), textScale: 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without motion the change is immediate', (tester) async {
    await show(tester, reducedMotion: true);
    await tester.tap(page());
    await tester.pump();
    expect(find.text('Thursday'), findsNothing);
    expect(find.text('24'), findsOneWidget);
  });

  testWidgets('works from the keyboard', (tester) async {
    await show(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    // In reading order the way out comes first, then the calendar.
    for (var i = 0; i < 3 && writes.isEmpty && closed == 0; i++) {
      if (FocusManager.instance.primaryFocus!.context!
              .findAncestorWidgetOfExactType<FocusableActionDetector>() !=
          null) {
        break;
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(writes, [true]);

    // The focus moved on to Done.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(closed, 1);
  });

  testWidgets('Escape and Not yet close it without a check-in', (tester) async {
    await show(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(closed, 1);
    await tester.tap(find.text('Not yet'));
    expect(closed, 2);
    expect(writes, isEmpty);
  });

  testWidgets('puts the page back when the check-in was not saved', (
    tester,
  ) async {
    await show(tester, saves: false);
    await tester.tap(page());
    await tester.pumpAndSettle();
    expect(writes, [true]);
    expect(page(), findsOneWidget);
  });

  testWidgets('a day already read opens torn off', (tester) async {
    await show(tester, readToday: true);
    expect(find.text('24'), findsOneWidget);
    expect(page(), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(writes, [false]);
    expect(page(), findsOneWidget);
  });
}
