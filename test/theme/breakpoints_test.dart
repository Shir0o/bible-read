import 'package:bible_read/theme/breakpoints.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => Breakpoints.debugWeb = true);
  tearDown(() => Breakpoints.debugWeb = null);

  Future<void> pump(WidgetTester tester, double width, Widget child) {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(MaterialApp(home: child));
  }

  testWidgets('the layout changes at 600 and 1100', (tester) async {
    final expected = {
      390.0: ScreenSize.phone,
      599.0: ScreenSize.phone,
      600.0: ScreenSize.tablet,
      1099.0: ScreenSize.tablet,
      1100.0: ScreenSize.laptop,
      1440.0: ScreenSize.laptop,
    };
    for (final MapEntry(key: width, value: size) in expected.entries) {
      late ScreenSize actual;
      await pump(
        tester,
        width,
        Builder(builder: (context) {
          actual = Breakpoints.of(context);
          return const SizedBox();
        }),
      );
      expect(actual, size, reason: '$width wide');
    }
  });

  testWidgets('PageWidth caps and centres its content', (tester) async {
    const content = SizedBox(key: Key('content'), height: 10, width: 5000);
    await pump(
      tester,
      1600,
      const SingleChildScrollView(child: PageWidth(child: content)),
    );
    // 1280 wide, centred in 1600, less 40 of padding on each side.
    expect(
      tester.getRect(find.byKey(const Key('content'))),
      const Rect.fromLTWH(200, 44, 1200, 10),
    );
  });
}
