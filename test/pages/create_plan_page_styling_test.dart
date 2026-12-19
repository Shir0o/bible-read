import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bible_read/pages/create_plan_page.dart';
import 'package:bible_read/theme/app_theme.dart';
import 'package:bible_read/widgets/book_picker_sheet.dart';
import 'package:bible_read/widgets/plan_day_list.dart';
import 'package:bible_read/widgets/sub_header.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

import '../helpers/stub_vibration_service.dart';

/// The Create plan page as rebuilt to the third-pass mock (#988).
void main() {
  late MockFirebaseAuth auth;
  late FakeFirebaseFirestore firestore;

  setUp(() {
    auth = MockFirebaseAuth(signedIn: true);
    firestore = FakeFirebaseFirestore();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: CreatePlanPage(
          auth: auth,
          firestore: firestore,
          vibrationService: const StubVibrationService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String lengthText(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('create_plan_length'))).data!;

  String previewText(WidgetTester tester) => tester
      .widget<Text>(find.descendant(
        of: find.byKey(const Key('create_plan_preview')),
        matching: find.byType(Text),
      ))
      .data!;

  testWidgets('a sub-page header and the five sections', (tester) async {
    await pumpPage(tester);

    expect(find.byType(AppBar), findsNothing);
    expect(find.widgetWithText(SubHeader, 'New plan'), findsOneWidget);
    for (final title in [
      "Who's reading",
      'Name',
      'What to read',
      'Pace',
      'Day one',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    for (final row in [
      'In order',
      'Balanced',
      '3 in Old, 1 in New',
      'Old Testament',
      'New Testament',
      'Choose books',
    ]) {
      expect(find.text(row), findsOneWidget, reason: row);
    }
    expect(find.text('Start date'), findsOneWidget);
    expect(
      find.text('Today, ${formatPlanDateShort(DateTime.now())}'),
      findsOneWidget,
    );
    // The first three days, then where the plan lands.
    expect(find.text('Genesis 1–4'), findsOneWidget);
    expect(find.textContaining('DAY 3 · ', findRichText: true), findsOneWidget);
    expect(find.textContaining('DAY 4 · ', findRichText: true), findsNothing);
    expect(lengthText(tester), '365 days');
    expect(previewText(tester), startsWith('365 reading days · ends '));
    expect(find.text('Start plan'), findsOneWidget);
  });

  testWidgets('the length stepper moves between lengths', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.byKey(const Key('create_plan_length_inc')));
    await tester.pumpAndSettle();
    expect(lengthText(tester), '730 days');
    expect(previewText(tester), startsWith('730 reading days · ends '));

    await tester.tap(find.byKey(const Key('create_plan_length_dec')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create_plan_length_dec')));
    await tester.pumpAndSettle();
    expect(lengthText(tester), '180 days');
  });

  testWidgets('the fixed distribution keeps its own length and days', (
    tester,
  ) async {
    await pumpPage(tester);

    await tester.tap(find.text('3 in Old, 1 in New'));
    await tester.pumpAndSettle();

    expect(find.text('Reading days'), findsNothing);
    expect(
        find.textContaining('three OT chapters on six days'), findsOneWidget);
    await tester.tap(find.byKey(const Key('create_plan_length_inc')));
    await tester.pumpAndSettle();
    expect(lengthText(tester), isNot('730 days'));
  });

  testWidgets('Choose books opens the book sheet and daily amounts', (
    tester,
  ) async {
    await pumpPage(tester);

    // Nothing is picked yet, so the book sheet opens straight away.
    await tester.tap(find.text('Choose books'));
    await tester.pumpAndSettle();
    expect(find.byKey(BookPickerKeys.sheet), findsOneWidget);
    await tester.tap(find.byKey(BookPickerKeys.quickSet('Gospels')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(BookPickerKeys.done));
    await tester.pumpAndSettle();

    expect(find.byKey(BookPickerKeys.sheet), findsNothing);
    expect(find.text('4 books · 89 chapters scheduled'), findsOneWidget);
    expect(find.text('Change books'), findsOneWidget);
    expect(find.text('Pace by'), findsOneWidget);
    expect(find.text('Chapters a day'), findsOneWidget);

    // A daily amount takes a stepper and reshapes the preview.
    await tester.tap(find.text('Chapters a day'));
    await tester.pumpAndSettle();
    expect(previewText(tester), startsWith('30 reading days'));
    await tester.tap(find.byKey(const Key('create_plan_chapters_inc')));
    await tester.pumpAndSettle();
    expect(previewText(tester), startsWith('23 reading days'));

    // Leaving Choose books goes back to the whole Bible paced by length.
    await tester.tap(find.text('In order'));
    await tester.pumpAndSettle();
    expect(find.text('Pace by'), findsNothing);
    expect(lengthText(tester), '365 days');
  });

  testWidgets('backing out of the book sheet keeps the reading method', (
    tester,
  ) async {
    await pumpPage(tester);

    await tester.tap(find.text('Choose books'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(BookPickerKeys.close));
    await tester.pumpAndSettle();

    expect(find.text('Change books'), findsNothing);
    expect(find.text('Pace by'), findsNothing);
    expect(lengthText(tester), '365 days');
  });

  testWidgets('the preview line opens the full schedule', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.byKey(const Key('create_plan_preview')));
    await tester.pumpAndSettle();

    expect(find.text('Full Schedule'), findsOneWidget);
    expect(find.textContaining('Genesis 1'), findsWidgets);
  });

  testWidgets(
      'the full schedule and preview line respect selected reading days', (
    tester,
  ) async {
    await pumpPage(tester);

    // Switch to Choose books with 1 chapter a day to keep schedule small and inspectable
    await tester.tap(find.text('Choose books'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(BookPickerKeys.tile('Genesis')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(BookPickerKeys.done));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chapters a day'));
    await tester.pumpAndSettle();

    // Toggle off Saturday (6). Note: Sunday (7) is already off by default.
    await tester.ensureVisible(find.text('Reading days'));
    await tester.tap(find.byKey(const Key('create_plan_day_6')));
    await tester.pumpAndSettle();

    // Open full schedule
    await tester.tap(find.byKey(const Key('create_plan_preview')));
    await tester.pumpAndSettle();

    expect(find.text('Full Schedule'), findsOneWidget);

    // Compute expected reading dates for Mon-Fri starting from today
    final expectedDates = <DateTime>[];
    var cursor = DateTime.now();
    cursor = DateTime(cursor.year, cursor.month, cursor.day);
    while (expectedDates.length < 5) {
      if (cursor.weekday >= DateTime.monday &&
          cursor.weekday <= DateTime.friday) {
        expectedDates.add(cursor);
      }
      cursor = cursor.add(const Duration(days: 1));
    }

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    // Day 1 reading should be on expectedDates[0], Day 2 on expectedDates[1]
    final firstItemText =
        '${months[expectedDates[0].month - 1]} ${expectedDates[0].day}';
    final secondItemText =
        '${months[expectedDates[1].month - 1]} ${expectedDates[1].day}';

    expect(
      tester
          .widget<Text>(find.byKey(const Key('create_plan_schedule_date_0')))
          .data,
      firstItemText,
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('create_plan_schedule_date_1')))
          .data,
      secondItemText,
    );

    // Close sheet
    Navigator.of(tester.element(find.text('Full Schedule'))).pop();
    await tester.pumpAndSettle();

    // Verify the preview line counts the reading days and names the end:
    // Genesis at 3 chapters a day is 17 reading days.
    expect(previewText(tester), startsWith('17 reading days · ends '));
  });

  testWidgets('a title is required', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text('Start plan'));
    await tester.pumpAndSettle();

    expect(find.text('Please enter a plan title.'), findsOneWidget);
    expect((await firestore.collection('custom_plans').get()).docs, isEmpty);
  });

  var fontsLoaded = false;
  Future<void> loadAppFonts() async {
    if (fontsLoaded) return;
    final spectral = FontLoader('Spectral');
    for (final asset in const [
      'Spectral-Regular.ttf',
      'Spectral-Medium.ttf',
      'Spectral-SemiBold.ttf',
    ]) {
      spectral.addFont(rootBundle.load('assets/fonts/$asset'));
    }
    await spectral.load();
    final hanken = FontLoader('Hanken Grotesk')
      ..addFont(
          rootBundle.load('assets/fonts/HankenGrotesk-VariableFont_wght.ttf'));
    await hanken.load();
    fontsLoaded = true;
  }

  Future<ColorScheme> pumpThemedPage(
    WidgetTester tester, {
    required Brightness brightness,
    required Size size,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final colorScheme = AppTheme.seededColorScheme(brightness);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appTheme(colorScheme),
        themeMode:
            brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
        darkTheme: AppTheme.appTheme(AppTheme.seededColorScheme(brightness)),
        home: CreatePlanPage(
          auth: auth,
          firestore: firestore,
          vibrationService: const StubVibrationService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return colorScheme;
  }

  Future<void> scrollUntilVisible(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      final scrollable = find.byType(Scrollable).first;
      final state = tester.state<ScrollableState>(scrollable);
      if (state.position.pixels > 0) {
        state.position.jumpTo(0);
        await tester.pumpAndSettle();
      }
    }
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
    } else {
      await tester.ensureVisible(finder);
    }
    await tester.pumpAndSettle();
  }

  void expectNoOverflow(WidgetTester tester, String label) {
    final errors = <Object?>[];
    var error = tester.takeException();
    while (error != null) {
      errors.add(error);
      error = tester.takeException();
    }
    expect(errors, isEmpty,
        reason: '$label reported widget-tree exceptions: $errors');
  }

  /// Matches [androidTapTargetGuideline]'s 48x48dp threshold on one node.
  void expectTapTarget(WidgetTester tester, Finder finder, String label) {
    final node = tester.getSemantics(finder);
    final data = node.getSemanticsData();
    expect(
      data.hasAction(SemanticsAction.tap),
      isTrue,
      reason: '$label has no tap action',
    );
    expect(node.rect.width, greaterThanOrEqualTo(48),
        reason: '$label width below the 48dp tap-target minimum');
    expect(node.rect.height, greaterThanOrEqualTo(48),
        reason: '$label height below the 48dp tap-target minimum');
  }

  group('create plan accessibility', () {
    setUpAll(loadAppFonts);

    for (final brightness in Brightness.values) {
      testWidgets(
          'form boundaries and labels meet contrast in ${brightness.name}',
          (tester) async {
        final colorScheme = await pumpThemedPage(
          tester,
          brightness: brightness,
          size: const Size(390, 844),
        );

        // Unselected radios use outline rather than the nearly invisible
        // outlineVariant.
        final radioBorders = <Color>[];
        for (final element in find.byType(Container).evaluate()) {
          final container = element.widget as Container;
          final decoration = container.decoration;
          if (decoration is BoxDecoration &&
              decoration.shape == BoxShape.circle &&
              decoration.border is Border) {
            radioBorders.add((decoration.border! as Border).top.color);
          }
        }
        expect(radioBorders, contains(colorScheme.outline));
        expect(radioBorders, isNot(contains(colorScheme.outlineVariant)));
        expect(radioBorders, contains(colorScheme.primary));

        // The resting name field boundary is the outline token too.
        final nameField = tester.widget<TextField>(
          find.byKey(const Key('create_plan_title')),
        );
        final resolvedDecoration = nameField.decoration!.applyDefaults(
          Theme.of(tester.element(find.byKey(const Key('create_plan_title'))))
              .inputDecorationTheme,
        );
        final enabledBorder =
            resolvedDecoration.enabledBorder! as OutlineInputBorder;
        final border = resolvedDecoration.border! as OutlineInputBorder;
        expect(enabledBorder.borderSide.color, colorScheme.outline);
        expect(enabledBorder.borderRadius,
            BorderRadius.circular(AppSpacing.rField));
        expect(border.borderSide.color, colorScheme.outline);

        // The "DAY 1" eyebrow clears 4.5:1 on the inset surface.
        await scrollUntilVisible(
            tester, find.byKey(const Key('create_plan_first_days')));
        final dayOneTexts = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byKey(const Key('create_plan_first_days')),
                matching: find.byType(Text),
              ),
            )
            .where((text) => text.textSpan != null);
        final dayOneSpan = (dayOneTexts.first.textSpan! as TextSpan)
            .children!
            .first as TextSpan;
        expect(dayOneSpan.text, 'DAY 1');
        expect(dayOneSpan.style?.color, colorScheme.onSurfaceVariant);
      });
    }

    for (final variant in const [
      (
        name: 'light 390x844',
        size: Size(390, 844),
        brightness: Brightness.light,
        textScale: 1.0,
      ),
      (
        name: 'dark 390x844',
        size: Size(390, 844),
        brightness: Brightness.dark,
        textScale: 1.0,
      ),
      (
        name: 'small 320x568 @ 1.6x',
        size: Size(320, 568),
        brightness: Brightness.light,
        textScale: 1.6,
      ),
    ]) {
      testWidgets('tap targets stay at least 48dp at ${variant.name}',
          (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await pumpThemedPage(
            tester,
            brightness: variant.brightness,
            size: variant.size,
            textScale: variant.textScale,
          );
          expectNoOverflow(tester, variant.name);

          final increment = find.byKey(const Key('create_plan_length_inc'));
          await scrollUntilVisible(tester, increment);
          final incrementSize = tester.getSize(increment);
          expect(incrementSize.width, greaterThanOrEqualTo(48),
              reason: 'length + button width at ${variant.name}');
          expect(incrementSize.height, greaterThanOrEqualTo(48),
              reason: 'length + button height at ${variant.name}');
          expectTapTarget(tester, increment, 'length + button');
          final decrement = find.byKey(const Key('create_plan_length_dec'));
          final decrementSize = tester.getSize(decrement);
          expect(decrementSize.width, greaterThanOrEqualTo(48),
              reason: 'length - button width at ${variant.name}');
          expect(decrementSize.height, greaterThanOrEqualTo(48),
              reason: 'length - button height at ${variant.name}');
          expectTapTarget(tester, decrement, 'length - button');

          final valueTapTarget = find.ancestor(
            of: find.byKey(const Key('create_plan_length')),
            matching: find.byType(InkWell),
          );
          expect(valueTapTarget, findsOneWidget);
          final valueSize = tester.getSize(valueTapTarget);
          expect(valueSize.width, greaterThanOrEqualTo(84),
              reason: 'length value width at ${variant.name}');
          expect(valueSize.height, greaterThanOrEqualTo(48),
              reason: 'length value height at ${variant.name}');
          expectTapTarget(tester, valueTapTarget, 'length value');

          final preview = find.byKey(const Key('create_plan_preview'));
          await scrollUntilVisible(tester, preview);
          final previewSize = tester.getSize(preview);
          expect(previewSize.height, greaterThanOrEqualTo(48),
              reason: 'preview line height at ${variant.name}');
          expectTapTarget(tester, preview, 'preview line');

          final chooseBooks = find.text('Choose books');
          await scrollUntilVisible(tester, chooseBooks);
          // The book picker sheet is not part of this page's fix and its
          // controls overflow at 1.6x text; choose books at normal scale.
          if (variant.textScale > 1.0) {
            tester.platformDispatcher.textScaleFactorTestValue = 1.0;
            await tester.pumpAndSettle();
            await scrollUntilVisible(tester, find.text('Choose books'));
          }
          await tester.tap(find.text('Choose books'));
          await tester.pumpAndSettle();
          await tester
              .tap(find.byKey(BookPickerKeys.quickSet('Old Testament')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(BookPickerKeys.done));
          await tester.pumpAndSettle();
          if (variant.textScale > 1.0) {
            tester.platformDispatcher.textScaleFactorTestValue =
                variant.textScale;
            await tester.pumpAndSettle();
          }
          expectNoOverflow(tester, '${variant.name} after choosing books');

          final change = find.byKey(const Key('create_plan_change_books'));
          await scrollUntilVisible(tester, change);
          final changeSize = tester.getSize(change);
          expect(changeSize.width, greaterThanOrEqualTo(48),
              reason: 'Change books width at ${variant.name}');
          expect(changeSize.height, greaterThanOrEqualTo(48),
              reason: 'Change books height at ${variant.name}');
          expectTapTarget(tester, change, 'Change books');

          expectNoOverflow(tester, '${variant.name} after scrolling');
        } finally {
          semantics.dispose();
        }
      });
    }
  });
}
