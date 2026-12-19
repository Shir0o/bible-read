import 'package:bible_read/pages/welcome_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

List<TextSpan> _spansOf(RichText widget) {
  final spans = <TextSpan>[];
  widget.text.visitChildren((span) {
    if (span is TextSpan) spans.add(span);
    return true;
  });
  return spans;
}

Finder _noticeFinder() {
  return find.byWidgetPredicate((widget) {
    if (widget is! RichText) return false;
    final texts = _spansOf(widget).map((s) => s.text).toSet();
    return texts
            .any((t) => t != null && t.startsWith('Notice at Collection')) &&
        texts.contains('Privacy Policy') &&
        texts.contains('Terms of Service');
  });
}

void main() {
  testWidgets('WelcomePage shows Notice at Collection with legal links', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WelcomePage(onGetStarted: () {}, onLogin: () {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(_noticeFinder(), findsOneWidget);

    final spans = _spansOf(tester.widget<RichText>(_noticeFinder()));
    final termsSpan = spans.firstWhere((s) => s.text == 'Terms of Service');
    expect(termsSpan.recognizer, isA<TapGestureRecognizer>());

    final privacySpan = spans.firstWhere((s) => s.text == 'Privacy Policy');
    expect(privacySpan.recognizer, isA<TapGestureRecognizer>());
  });

  testWidgets('WelcomePage does not overflow on a small screen at 1.6x text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(1.6),
          ),
          child: child!,
        ),
        home: WelcomePage(onGetStarted: () {}, onLogin: () {}),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
