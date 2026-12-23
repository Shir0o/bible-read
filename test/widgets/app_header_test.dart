import 'package:bible_read/theme/app_theme.dart';
import 'package:bible_read/widgets/app_header.dart';
import 'package:bible_read/widgets/sun_mark.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/stub_vibration_service.dart';

// ignore: must_be_immutable
class _NoPhotoUser extends MockUser {
  _NoPhotoUser() : super(uid: 'u1', displayName: 'Ada Reader');

  @override
  String? get photoURL => null;
}

void main() {
  Future<void> pumpHeader(
    WidgetTester tester, {
    required Size size,
    required double textScale,
    required String eyebrow,
    required String title,
    ThemeMode themeMode = ThemeMode.light,
    AppHeaderAction? action,
    Widget? status,
    Widget? syncIndicator,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final auth = MockFirebaseAuth(
      mockUser: _NoPhotoUser(),
      signedIn: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.appTheme(AppTheme.designLightScheme),
        darkTheme: AppTheme.appTheme(AppTheme.designDarkScheme),
        themeMode: themeMode,
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              size: size,
              devicePixelRatio: 1.0,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child!,
          );
        },
        home: Scaffold(
          body: AppHeader(
            auth: auth,
            firestore: FakeFirebaseFirestore(),
            vibrationService: const StubVibrationService(),
            dateProvider: DateTime.now,
            eyebrow: eyebrow,
            title: title,
            action: action,
            status: status,
            syncIndicator: syncIndicator,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'narrow 320x568 @ 1.6x stacks the title full-width under the top row',
    (tester) async {
      await pumpHeader(
        tester,
        size: const Size(320, 568),
        textScale: 1.6,
        eyebrow: 'Monday, December 23',
        title: 'Good morning',
        status: SunMark(size: 34, done: true, onTap: () {}),
        syncIndicator: const SizedBox(key: ValueKey('sync'), width: 12),
      );

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('app_header_top_row')), findsOneWidget);

      final title = find.byKey(const ValueKey('app_header_title'));
      final eyebrow = find.byKey(const ValueKey('app_header_eyebrow'));
      final topRow = find.byKey(const ValueKey('app_header_top_row'));
      final titleRect = tester.getRect(title);
      final topRowRect = tester.getRect(topRow);

      // Inner width at 320px is 280px after 20px horizontal padding.
      expect(titleRect.left, moreOrLessEquals(20));
      expect(titleRect.right, moreOrLessEquals(300));
      expect(titleRect.width, moreOrLessEquals(280));

      // The title sits on its own row below the eyebrow + right chrome.
      expect(titleRect.top, greaterThanOrEqualTo(topRowRect.bottom + 3));
      expect(
        titleRect.overlaps(tester.getRect(find.byTooltip('Open menu'))),
        isFalse,
      );
      expect(
        titleRect.overlaps(tester.getRect(find.byType(SunMark))),
        isFalse,
      );

      // Eyebrow scaling is gently clamped and the title keeps its own clamp.
      final eyebrowScaler = MediaQuery.textScalerOf(
        tester.element(eyebrow),
      );
      expect(eyebrowScaler.scale(11), closeTo(13.75, 0.01));
      final titleScaler = MediaQuery.textScalerOf(tester.element(title));
      expect(titleScaler.scale(32), closeTo(32 * 1.15, 0.01));
    },
  );

  testWidgets(
    'narrow 320x568 @ 1.6x keeps action pill and avatar >= 48dp without overflow',
    (tester) async {
      await pumpHeader(
        tester,
        size: const Size(320, 568),
        textScale: 1.6,
        eyebrow: 'Your path',
        title: 'Path',
        action: AppHeaderAction(label: 'New plan', onPressed: () {}),
      );

      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('app_header_top_row')), findsOneWidget);

      final titleRect = tester.getRect(
        find.byKey(const ValueKey('app_header_title')),
      );
      expect(titleRect.left, moreOrLessEquals(20));
      expect(titleRect.right, moreOrLessEquals(300));

      final actionRect = tester.getRect(
        find.ancestor(
          of: find.text('New plan'),
          matching: find.byType(InkWell),
        ),
      );
      final avatarRect = tester.getRect(find.byTooltip('Open menu'));
      expect(actionRect.height, greaterThanOrEqualTo(48));
      expect(actionRect.width, greaterThanOrEqualTo(48));
      expect(avatarRect.width, greaterThanOrEqualTo(48));
      expect(avatarRect.height, greaterThanOrEqualTo(48));
      expect(titleRect.overlaps(actionRect), isFalse);
      expect(titleRect.overlaps(avatarRect), isFalse);
    },
  );

  for (final entry in const {
    'light': ThemeMode.light,
    'dark': ThemeMode.dark,
  }.entries) {
    testWidgets(
      'standard 390x844 @ 1.0x ${entry.key} preserves the single-row layout',
      (tester) async {
        await pumpHeader(
          tester,
          size: const Size(390, 844),
          textScale: 1.0,
          themeMode: entry.value,
          eyebrow: 'Monday, December 23',
          title: 'Good morning',
          action: AppHeaderAction(label: 'Invite', onPressed: () {}),
        );

        expect(tester.takeException(), isNull);
        expect(
          find.byKey(const ValueKey('app_header_top_row')),
          findsNothing,
        );

        final titleRect = tester.getRect(
          find.byKey(const ValueKey('app_header_title')),
        );
        final eyebrowRect = tester.getRect(
          find.byKey(const ValueKey('app_header_eyebrow')),
        );
        final actionRect = tester.getRect(
          find.ancestor(
            of: find.text('Invite'),
            matching: find.byType(InkWell),
          ),
        );
        final avatarRect = tester.getRect(find.byTooltip('Open menu'));

        expect(eyebrowRect.left, moreOrLessEquals(20));
        expect(titleRect.left, moreOrLessEquals(20));
        expect(titleRect.top, greaterThan(eyebrowRect.top));
        // The title shares its row with the right-side chrome instead of
        // spanning underneath it.
        expect(titleRect.right, lessThanOrEqualTo(actionRect.left));
        expect(titleRect.overlaps(actionRect), isFalse);
        expect(titleRect.overlaps(avatarRect), isFalse);
      },
    );
  }
}
