import 'dart:io';

import 'package:bible_read/l10n/app_localizations.dart';
import 'package:bible_read/pages/welcome_page.dart';
import 'package:bible_read/theme/app_theme.dart';
import 'package:bible_read/widgets/auth/auth_background.dart';
import 'package:bible_read/widgets/notice_at_collection.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// Loads the bundled fonts, so layout is measured with the real glyph widths.
Future<void> _loadAppFonts() async {
  const families = {
    AppTheme.fontUi: ['HankenGrotesk-VariableFont_wght'],
    AppTheme.fontSerif: ['Spectral-Regular', 'Spectral-Italic'],
  };
  for (final family in families.entries) {
    final loader = FontLoader(family.key);
    for (final file in family.value) {
      final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}

Future<void> _pumpAt(
  WidgetTester tester,
  Size size, {
  Locale locale = const Locale('en'),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  // A status bar and a three-button navigation bar.
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: WelcomePage(onGetStarted: () {}, onLogin: () {}),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadAppFonts);

  for (final locale in const [Locale('en'), Locale('es')]) {
    for (final size in const [
      Size(360, 640),
      Size(390, 844),
      Size(412, 915),
    ]) {
      testWidgets(
          'notice and Start Reading are on screen together, '
          '${locale.languageCode} $size', (tester) async {
        await _pumpAt(tester, size, locale: locale);

        final visible = Rect.fromLTRB(0, 24, size.width, size.height - 48);
        for (final finder in [
          find.byType(FilledButton),
          find.byType(NoticeAtCollection),
        ]) {
          final rect = tester.getRect(finder);
          expect(visible.contains(rect.topLeft), isTrue, reason: '$rect');
          expect(rect.bottom, lessThanOrEqualTo(visible.bottom));
        }
        expect(
          tester.getTopLeft(find.byType(NoticeAtCollection)).dy,
          greaterThan(tester.getBottomLeft(find.byType(TextButton)).dy - 1),
        );
      });
    }
  }

  for (final size in const [Size(390, 844), Size(412, 915)]) {
    testWidgets('title starts below the photo at $size', (tester) async {
      await _pumpAt(tester, size);

      final photo = tester.getRect(find.byType(AuthHero));
      final title = tester
          .getRect(find.textContaining('Read Together', findRichText: true));
      expect(photo.height, greaterThan(size.height * 0.3));
      expect(title.top, greaterThanOrEqualTo(photo.bottom));
    });
  }

  testWidgets('notice says what is collected, why, and that it is not sold', (
    tester,
  ) async {
    await _pumpAt(tester, const Size(412, 915));

    expect(
      find.text(
        'Notice at Collection: We collect your reading activity and '
        'diagnostic data to run the app, plus your name, email, and photo if '
        "you sign in. We don't sell your personal information. "
        'Privacy Policy and Terms of Service.',
        findRichText: true,
      ),
      findsOneWidget,
    );
  });

  testWidgets('no overflow on a small screen at 2x text in Spanish', (
    tester,
  ) async {
    await _pumpAt(tester, const Size(320, 568),
        locale: const Locale('es'), textScale: 2);

    expect(tester.takeException(), isNull);
  });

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
