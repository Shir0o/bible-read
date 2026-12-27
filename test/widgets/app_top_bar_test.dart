import 'dart:ui' show Tristate;

import 'package:bible_read/theme/app_theme.dart';
import 'package:bible_read/theme/breakpoints.dart';
import 'package:bible_read/widgets/app_top_bar.dart';
import 'package:bible_read/widgets/check_in_calendar_button.dart';
import 'package:bible_read/widgets/nav_glyphs.dart';
import 'package:bible_read/widgets/responsive_scaffold.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => Breakpoints.debugWeb = true);
  tearDown(() => Breakpoints.debugWeb = null);

  late List<int> tapped;
  late int checkIns;

  Future<void> pump(
    WidgetTester tester,
    double width, {
    double textScale = 1,
  }) async {
    tapped = [];
    checkIns = 0;
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const color = Colors.black;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appTheme(AppTheme.designLightScheme),
        home: ResponsiveScaffold(
          selectedIndex: 0,
          onDestinationSelected: tapped.add,
          pages: const [Text('page')],
          topBarActions: [
            CheckInCalendarButton(
              date: DateTime(2026, 11, 12),
              done: false,
              onPressed: () => checkIns++,
            ),
            TopBarAccountButton(user: null, onPressed: () {}),
          ],
          destinations: const [
            NavigationDestination(
              icon: TodayGlyph(color: color),
              label: 'Today',
            ),
            NavigationDestination(
              icon: CircleGlyph(color: color),
              label: 'Circle',
            ),
            NavigationDestination(icon: PathGlyph(color: color), label: 'Path'),
          ],
        ),
      ),
    );
  }

  testWidgets('laptop widths get the top bar, tablets the rail', (
    tester,
  ) async {
    await pump(tester, 1100);
    expect(find.byType(AppTopBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.text('Bible Read'), findsOneWidget);

    await pump(tester, 1099);
    expect(find.byType(AppTopBar), findsNothing);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(BookGlyph), findsOneWidget);
  });

  testWidgets('the apps keep their rail at every wide size', (tester) async {
    Breakpoints.debugWeb = false;
    await pump(tester, 1440);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(AppTopBar), findsNothing);
    expect(find.byType(BookGlyph), findsNothing);
  });

  testWidgets('buttons are named, at least 44 high, and say what is open', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester, 1440);

    for (final label in [
      'Today',
      'Circle',
      'Path',
      'Open today’s check-in',
      'Your account and settings',
    ]) {
      final node = tester.getSemantics(find.bySemanticsLabel(label));
      expect(node.flagsCollection.isButton, isTrue, reason: label);
      expect(node.rect.height, greaterThanOrEqualTo(44), reason: label);
      expect(node.rect.width, greaterThanOrEqualTo(44), reason: label);
    }
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Today'))
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );
    handle.dispose();
  });

  testWidgets('works from the keyboard and shows where the focus is', (
    tester,
  ) async {
    await pump(tester, 1440);
    Iterable<BoxDecoration> rings() => tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.border?.top.width == 3);
    expect(rings(), isEmpty);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(rings(), hasLength(1));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(tapped, [1]);
  });

  testWidgets('fits large text at the narrowest laptop width', (tester) async {
    await pump(tester, 1100, textScale: 3);
    expect(tester.takeException(), isNull);
  });
}
