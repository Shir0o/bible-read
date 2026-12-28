import 'package:bible_read/l10n/app_localizations.dart';
import 'package:bible_read/main.dart';
import 'package:bible_read/models/group.dart';
import 'package:bible_read/pages/call_schedule_page.dart';
import 'package:bible_read/pages/community_page.dart';
import 'package:bible_read/pages/edit_group_page.dart';
import 'package:bible_read/pages/group_members_page.dart';
import 'package:bible_read/pages/join_by_code_page.dart';
import 'package:bible_read/pages/main_page.dart';
import 'package:bible_read/pages/share_code_page.dart';
import 'package:bible_read/pages/signup_page.dart';
import 'package:bible_read/services/group_service.dart';
import 'package:bible_read/services/nudge_service.dart';
import 'package:bible_read/services/reading_status_service.dart';
import 'package:bible_read/services/vibration_service.dart';
import 'package:bible_read/theme/app_theme.dart';
import 'package:bible_read/theme/breakpoints.dart';
import 'package:bible_read/widgets/community/invite_welcome.dart';
import 'package:bible_read/widgets/join_code_keys.dart';
import 'package:bible_read/widgets/legal_consent_line.dart';
import 'package:bible_read/widgets/nudge_sheet.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Vibration extends VibrationService {
  @override
  Future<void> lightImpact() async {}

  @override
  Future<void> mediumImpact() async {}
}

class _Messaging extends Fake implements FirebaseMessaging {}

const _laptop = Size(1440, 2600);
const _tablet = Size(834, 2600);
const _phone = Size(390, 2600);

/// Each layout, both sides of the two breakpoints, and the narrowest window.
const _widths = [
  _laptop,
  Size(1100, 2600),
  Size(1099, 2600),
  _tablet,
  Size(600, 2600),
  Size(599, 2600),
  _phone,
  Size(320, 2600),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(Firebase.initializeApp);

  late FakeFirebaseFirestore firestore;
  late MockFirebaseAuth auth;
  late GroupService groupService;
  late Group morning;
  final vibration = _Vibration();
  final now = DateTime(2026, 11, 12, 7);

  Future<Group> addGroup(
    String id,
    String name, {
    String owner = 'elias',
    bool isPublic = false,
    String? code,
    List<String> members = const [],
  }) async {
    final ref = firestore.collection('groups').doc(id);
    await ref.set({
      'name': name,
      'ownerUid': owner,
      'memberCount': members.length,
      'isPublic': isPublic,
    });
    if (code != null) {
      await ref.collection('private').doc('code').set({'code': code});
      await firestore.collection('joinCodes').doc(code).set({'groupId': id});
    }
    for (final uid in members) {
      await ref.collection('members').doc(uid).set({
        'uid': uid,
        'name': uid == 'sam'
            ? 'Sam Rivera'
            : '${uid[0].toUpperCase()}${uid.substring(1)}',
        'role': uid == owner ? 'owner' : 'member',
        'joinedAt': Timestamp.fromDate(now),
      });
    }
    return Group.fromFirestore(await ref.get());
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Breakpoints.debugWeb = true;
    firestore = FakeFirebaseFirestore();
    auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(uid: 'sam', displayName: 'Sam Rivera'),
    );
    groupService = GroupService(firestore: firestore);
    morning = await addGroup(
      'morning',
      'Morning Light',
      code: 'K7M4QD',
      members: ['sam', 'elias', 'lydia'],
    );
    await addGroup(
      'table',
      'Sunday Table',
      owner: 'ana',
      code: 'H3X9PB',
      members: ['sam', 'ana'],
    );
    await addGroup('dawn', 'Dawn Readers', isPublic: true, code: 'DAWN23');
    await addGroup('walk', 'Gospel Walk', isPublic: true);
    final day = firestore
        .collection('groups/morning/read_log')
        .doc('2026-11-12')
        .collection('entries');
    await day.doc('elias').set({
      'uid': 'elias',
      'groupId': 'morning',
      'dateId': '2026-11-12',
      'name': 'Elias',
      'timestamp': Timestamp.fromDate(now),
    });
  });
  tearDown(() => Breakpoints.debugWeb = null);

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    // SkeletonLoader holds for its 1000ms minimum.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    Size size = _laptop,
    double textScale = 1,
    bool dark = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.appTheme(
          dark ? AppTheme.designDarkScheme : AppTheme.designLightScheme,
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: home,
      ),
    );
    await settle(tester);
  }

  Widget circle() => CommunityPage(
        auth: auth,
        firestore: firestore,
        groupService: groupService,
        readingStatusService:
            ReadingStatusService(firestore: firestore, auth: auth),
        vibrationService: vibration,
        dateProvider: () => now,
      );

  Widget members() => GroupMembersPage(
        group: morning,
        groupService: groupService,
        nudgeService: NudgeService(firestore: firestore),
        auth: auth,
        vibrationService: vibration,
        currentDate: now,
      );

  Widget settings() => EditGroupPage(
        group: morning,
        groupService: groupService,
        auth: auth,
        vibrationService: vibration,
        dateProvider: () => now,
      );

  Widget share() => ShareCodePage(
        group: morning,
        groupService: groupService,
        vibrationService: vibration,
      );

  Widget joinCode({String? code}) => JoinByCodePage(
        initialCode: code,
        groupService: groupService,
        auth: auth,
        vibrationService: vibration,
      );

  Widget callers() => CallSchedulePage(
        group: morning,
        groupService: groupService,
        vibrationService: vibration,
      );

  Widget invited() => InviteWelcome(
        code: 'K7M4QD',
        onCreateAccount: () {},
        onLogin: () {},
      );

  final pages = <String, Widget Function()>{
    'Circle': circle,
    'Members': members,
    'Group settings': settings,
    'Invite': share,
    'Enter a code': () => joinCode(code: 'DAWN23'),
    'Caller reminders': callers,
    'signed-out invite': invited,
  };

  for (final MapEntry(key: name, value: page) in pages.entries) {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('$name fits every width at ${scale}x text', (tester) async {
        for (final size in _widths) {
          // A new tree each time, so nothing carries over between sizes.
          await tester.pumpWidget(const SizedBox.shrink());
          await pump(tester, page(), size: size, textScale: scale);
          expect(tester.takeException(), isNull, reason: '${size.width}');
        }
      });
    }

    testWidgets('$name shows in dark mode', (tester) async {
      await pump(tester, page(), dark: true);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in const [_laptop, _tablet, _phone]) {
    final width = size.width.toInt();

    testWidgets('Circle at $width: people, chips and the Invite page', (
      tester,
    ) async {
      await pump(tester, circle(), size: size);
      expect(find.byKey(const ValueKey('status_lydia')), findsOneWidget);
      expect(
        find.text('Your circle today'),
        size == _laptop ? findsOneWidget : findsNothing,
      );
      expect(find.textContaining('Elias'), findsWidgets);

      await tester.tap(find.text('Sunday Table'));
      await settle(tester);
      expect(find.byKey(const ValueKey('status_ana')), findsOneWidget);
      expect(find.byKey(const ValueKey('status_lydia')), findsNothing);

      // The page opens on the group that was picked.
      await tester.tap(find.text('Invite'));
      await settle(tester);
      expect(find.text('Bring people in'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Code: H 3 X 9 P B'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('web-back')));
      await settle(tester);
      expect(find.text('Bring people in'), findsNothing);
    });

    testWidgets('Circle at $width: a Nudge opens its composer', (tester) async {
      await pump(tester, circle(), size: size);
      if (size == _laptop) {
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('status_lydia')),
            matching: find.byType(TextButton),
          ),
        );
      } else {
        await tester.tap(find.byKey(const ValueKey('status_lydia')));
      }
      await settle(tester);
      expect(find.text('Send nudge'), findsOneWidget);
      // A dialog where there is room for one, else a sheet.
      expect(
        find.byType(Dialog),
        size == _phone ? findsNothing : findsOneWidget,
      );
      await tester.tap(find.byIcon(Icons.close));
      await settle(tester);
      expect(find.text('Send nudge'), findsNothing);
    });

    testWidgets('empty Circle at $width offers the three ways in', (
      tester,
    ) async {
      auth = MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'new'));
      await pump(tester, circle(), size: size);
      expect(find.text('No one here yet'), findsOneWidget);
      expect(find.text('Invite'), findsNothing);
      expect(find.text('Create a group'), findsOneWidget);

      await tester.tap(find.text('Find a group'));
      await settle(tester);
      expect(find.text('Dawn Readers'), findsOneWidget);
      expect(find.text('Morning Light'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('find-group-search')),
        'walk',
      );
      await settle(tester);
      expect(find.text('Dawn Readers'), findsNothing);
      expect(find.text('Gospel Walk'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('join_walk')));
      await settle(tester);
      // Joining closes the page and goes back to Circle.
      expect(find.byKey(const Key('find-group-search')), findsNothing);
      final joined = await firestore.doc('groups/walk/members/new').get();
      expect(joined.exists, isTrue);
    });

    testWidgets('Enter a code at $width joins the group found', (tester) async {
      await pump(tester, joinCode(), size: size);
      await tester.enterText(find.byKey(JoinCodeKeys.codeField), 'DAWN23');
      await tester.tap(find.byKey(JoinCodeKeys.findButton));
      await settle(tester);
      expect(find.text('Dawn Readers'), findsOneWidget);
      expect(find.text('No code?'), findsOneWidget);

      await tester.tap(find.byKey(JoinCodeKeys.confirmButton));
      await settle(tester);
      final joined = await firestore.doc('groups/dawn/members/sam').get();
      expect(joined.exists, isTrue);
    });

    testWidgets('Invite at $width copies the link', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await pump(tester, share(), size: size);

      await tester.tap(find.byKey(JoinCodeKeys.shareButton));
      await settle(tester);
      expect(copied, endsWith('/f/#c=K7M4QD'));
    });

    testWidgets('Members at $width: roster, invite row and settings', (
      tester,
    ) async {
      await pump(tester, members(), size: size);
      expect(find.text('3 members · 0 read today'), findsOneWidget);
      expect(find.byKey(const Key('group_members_invite_row')), findsOneWidget);
      expect(
        find.byKey(const Key('group-members-caller-checkin')),
        findsOneWidget,
      );
      await tester.tap(find.text('Group settings'));
      await settle(tester);
      expect(find.byType(EditGroupPage), findsOneWidget);
    });

    testWidgets('Group settings at $width: the owner saves a new name', (
      tester,
    ) async {
      auth = MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'elias'));
      await pump(tester, settings(), size: size);
      expect(find.text('Delete Group'), findsOneWidget);
      expect(find.text('Leave Group'), findsNothing);
      expect(
        find.byKey(const Key('edit-group-call-schedule')),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('group-settings-name')),
        'Evening Light',
      );
      await tester.tap(find.byKey(const Key('group-settings-save')));
      await settle(tester);
      final saved = await firestore.doc('groups/morning').get();
      expect(saved.data()!['name'], 'Evening Light');
    });

    testWidgets('Group settings at $width: a member can only leave', (
      tester,
    ) async {
      await pump(tester, settings(), size: size);
      expect(find.text('Delete Group'), findsNothing);
      expect(find.byKey(const Key('group-settings-save')), findsNothing);
      await tester.tap(find.text('Leave Group'));
      await settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('Caller reminders at $width: choose a caller and save', (
      tester,
    ) async {
      await pump(tester, callers(), size: size);
      await tester.tap(find.byKey(const Key('call-schedule-caller-1')));
      await settle(tester);
      await tester.tap(find.text('Elias').last);
      await settle(tester);
      await tester.tap(find.byKey(const Key('call-schedule-save')));
      await settle(tester);
      final saved =
          await firestore.doc('groups/morning/private/callSchedule').get();
      expect(saved.data()!['1']['callerUid'], 'elias');
    });
  }

  for (final scale in const [1.0, 2.0]) {
    testWidgets('empty Circle and Find a group fit at ${scale}x text', (
      tester,
    ) async {
      auth = MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'new'));
      for (final size in _widths) {
        await tester.pumpWidget(const SizedBox.shrink());
        await pump(tester, circle(), size: size, textScale: scale);
        expect(tester.takeException(), isNull, reason: '${size.width}');

        await tester.ensureVisible(find.text('Find a group'));
        await tester.tap(find.text('Find a group'));
        await settle(tester);
        expect(find.text('Dawn Readers'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '${size.width}');
      }
    });

    testWidgets('the Nudge composer fits at ${scale}x text', (tester) async {
      for (final size in _widths) {
        await tester.pumpWidget(const SizedBox.shrink());
        await pump(
          tester,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showNudgeSheet(
                context,
                person: NudgePerson(name: 'Lydia'),
                onSend: (_) async => NudgeResult.sent,
                vibrationService: vibration,
              ),
              child: const Text('open'),
            ),
          ),
          // A short window, as a laptop or a phone really is.
          size: Size(size.width, 700),
          textScale: scale,
        );
        await tester.tap(find.text('open'));
        await settle(tester);
        expect(find.text('Send nudge'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '${size.width}');
      }
    });
  }

  testWidgets('a sent Nudge confirms and closes', (tester) async {
    for (final size in const [_laptop, _phone]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showNudgeSheet(
              context,
              person: NudgePerson(name: 'Lydia'),
              onSend: (_) async => NudgeResult.sent,
              vibrationService: vibration,
            ),
            child: const Text('open'),
          ),
        ),
        size: size,
      );
      await tester.tap(find.text('open'));
      await settle(tester);
      await tester.tap(find.text('Send nudge'));
      await settle(tester);
      expect(find.text('Nudge sent to Lydia'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await settle(tester);
      expect(find.text('Nudge sent to Lydia'), findsNothing);
    }
  });

  testWidgets('a signed-out visitor with an invite link sees the code', (
    tester,
  ) async {
    auth = MockFirebaseAuth();
    final before = incomingLinkHandler;
    incomingLinkHandler = IncomingLinkHandler(auth: auth);
    addTearDown(() => incomingLinkHandler = before);
    await incomingLinkHandler
        .handleUri(Uri.parse('https://example.com/f/#c=K7M4QD'));

    await pump(
      tester,
      MainPage(auth: auth, firestore: firestore, messaging: _Messaging()),
      size: const Size(1440, 900),
    );
    expect(find.byType(InviteWelcome), findsOneWidget);
    expect(find.text('K7M4QD'), findsOneWidget);
    expect(find.byType(LegalConsentLine), findsOneWidget);

    await tester.tap(find.text('Create an account'));
    await settle(tester);
    expect(find.byType(SignupPage), findsOneWidget);
  });
}
