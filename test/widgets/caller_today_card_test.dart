import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/models/group.dart';
import 'package:bible_read/models/group_call_schedule.dart';
import 'package:bible_read/services/app_check_service.dart';
import 'package:bible_read/services/call_checkin_service.dart';
import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/services/group_service.dart';
import 'package:bible_read/services/vibration_service.dart';
import 'package:bible_read/widgets/caller_today_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore firestore;
  late GroupService groupService;
  const group = Group(id: 'g1', name: 'Study', ownerUid: 'u1');
  const slot = CallerSlot(
    time: TimeOfDay(hour: 19, minute: 0),
    callerUid: 'u2',
  );
  final date = DateTime(2026, 3, 4, 9);

  setUp(() {
    firestore = FakeFirebaseFirestore();
    groupService = GroupService(firestore: firestore);
    ErrorLogger.muteForTest = true;
  });

  Future<void> pumpCard(
    WidgetTester tester, {
    List<String> chapters = const ['John 3'],
    Future<void> Function(String text)? onShare,
    Future<void> Function(String text)? onCopy,
    Future<void> Function(Uri url)? onOpenUrl,
    CallCheckinService? callCheckinService,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: CallerTodayCard(
              group: group,
              slot: slot,
              date: date,
              chapters: chapters,
              uid: 'u2',
              groupService: groupService,
              vibrationService: const VibrationService(),
              callCheckinService: callCheckinService,
              appLink: 'https://example.test/app',
              onShare: onShare,
              onCopy: onCopy,
              onOpenUrl: onOpenUrl,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> seedAttendanceMembers() async {
    final dateKey = '2026-03-04';
    await firestore.collection('groups').doc('g1').set({
      'name': 'Study',
      'ownerUid': 'u2',
      'isPublic': false,
    });
    final members =
        firestore.collection('groups').doc('g1').collection('members');
    await members.doc('u2').set({
      'uid': 'u2',
      'name': 'Caller',
      'role': 'owner',
    });
    await members.doc('u3').set({
      'uid': 'u3',
      'name': 'Ada',
      'role': 'member',
      'callerCheckIn': true,
    });
    await members.doc('u4').set({
      'uid': 'u4',
      'name': 'Ben',
      'role': 'member',
      'callerCheckIn': true,
    });
    await members.doc('u5').set({
      'uid': 'u5',
      'name': 'Cy',
      'role': 'member',
    });
    await firestore
        .collection('groups')
        .doc('g1')
        .collection('schedule')
        .doc(dateKey)
        .set({
      'chapters': ['John 3']
    });
    await firestore
        .collection('groups')
        .doc('g1')
        .collection('progress')
        .doc(dateKey)
        .collection('entries')
        .doc('u4')
        .set({'count': 1, 'done': true, 'uid': 'u4'});
  }

  testWidgets('shows today\'s reading, editable message, and actions',
      (tester) async {
    String? sharedText;
    String? copiedText;
    Uri? openedUrl;
    await pumpCard(
      tester,
      onShare: (text) async => sharedText = text,
      onCopy: (text) async => copiedText = text,
      onOpenUrl: (url) async => openedUrl = url,
    );

    expect(find.text("You're the caller today"), findsOneWidget);
    expect(find.text('Study · 7:00 PM'), findsOneWidget);
    expect(find.text('John 3'), findsOneWidget);

    final field = tester.widget<TextField>(
      find.byKey(const Key('caller-card-message')),
    );
    final initial = field.controller!.text;
    expect(initial, contains('Study'));
    expect(initial, contains('John 3'));
    expect(initial, contains('7:00 PM'));
    expect(initial, contains('https://example.test/app'));
    expect(initial.toLowerCase(), isNot(contains('host')));

    await tester.tap(find.byKey(const Key('caller-card-copy')));
    await tester.pumpAndSettle();
    expect(copiedText, initial);
    expect(find.text('Text copied'), findsOneWidget);

    await tester.tap(find.byKey(const Key('caller-card-share')));
    await tester.pumpAndSettle();
    expect(sharedText, initial);

    await tester.tap(find.byKey(const Key('caller-card-calendar')));
    await tester.pumpAndSettle();
    expect(openedUrl, isNotNull);
    expect(openedUrl!.host, 'calendar.google.com');
    expect(openedUrl!.queryParameters['text'], 'Study Bible reading call');
    expect(openedUrl!.queryParameters['details'], contains('John 3'));
    expect(openedUrl!.queryParameters['details'],
        isNot(contains('https://example.test/app')));
    expect(openedUrl!.queryParameters['details'], isNot(contains('#c=')));

    final events = await firestore
        .collection('groups')
        .doc('g1')
        .collection('callerActivity')
        .get();
    expect(events.docs.where((d) => d.data()['type'] == 'open'), hasLength(1));
    expect(events.docs.where((d) => d.data()['type'] == 'share'), hasLength(1));
    expect(events.docs.where((d) => d.data()['type'] == 'copy'), hasLength(1));
  });

  testWidgets('edited message is what gets shared', (tester) async {
    String? sharedText;
    await pumpCard(tester, onShare: (text) async => sharedText = text);

    await tester.enterText(
      find.byKey(const Key('caller-card-message')),
      'Our own words for today',
    );
    await tester.tap(find.byKey(const Key('caller-card-share')));
    await tester.pumpAndSettle();

    expect(sharedText, 'Our own words for today');
  });

  testWidgets('rest day still shows the card with a no-reading message',
      (tester) async {
    await pumpCard(tester, chapters: const []);

    expect(find.text('No reading scheduled today'), findsNWidgets(2));
    final field = tester.widget<TextField>(
      find.byKey(const Key('caller-card-message')),
    );
    expect(field.controller!.text, contains('Study'));
    expect(field.controller!.text, contains('https://example.test/app'));
  });

  testWidgets('caller picks opted-in attendees and marks their Reading',
      (tester) async {
    await seedAttendanceMembers();
    Map<String, dynamic>? payload;
    await pumpCard(
      tester,
      callCheckinService: CallCheckinService(
        invoker: (data) async {
          payload = data;
          return {
            'marked': ['u3'],
            'alreadyMarked': [],
            'skipped': [],
          };
        },
      ),
    );

    expect(find.text('Who was on the call?'), findsOneWidget);
    expect(find.byKey(const Key('caller-checkin-member-u3')), findsOneWidget);
    expect(find.byKey(const Key('caller-checkin-member-u4')), findsOneWidget);
    // Members who did not agree to caller check-in are not listed.
    expect(find.byKey(const Key('caller-checkin-member-u5')), findsNothing);
    expect(find.byKey(const Key('caller-checkin-member-u2')), findsNothing);
    expect(find.text('Already marked'), findsOneWidget);

    await tester.tap(find.byKey(const Key('caller-checkin-member-u3')));
    await tester.pump();
    expect(find.text('Mark reading for 1 person'), findsOneWidget);

    await tester.tap(find.byKey(const Key('caller-checkin-submit')));
    await tester.pumpAndSettle();

    expect(payload, {
      'groupId': 'g1',
      'date': '2026-03-04',
      'uids': ['u3'],
    });
    expect(find.text('Reading marked for 1 person'), findsOneWidget);
    expect(find.text('Already marked'), findsNWidgets(2));
  });

  testWidgets('a Reading a Reschedule moved to today can still be checked in',
      (tester) async {
    await seedAttendanceMembers();
    await firestore
        .doc('groups/g1/progress/2026-03-04/entries/u4')
        .update({'read': false});
    await pumpCard(tester);

    expect(find.text('Already marked'), findsNothing);
    await tester.tap(find.byKey(const Key('caller-checkin-member-u4')));
    await tester.pump();
    expect(find.text('Mark reading for 1 person'), findsOneWidget);
  });

  testWidgets('failed caller check-in rolls back the optimistic selection',
      (tester) async {
    await seedAttendanceMembers();
    await pumpCard(
      tester,
      callCheckinService: CallCheckinService(
        invoker: (_) async => throw StateError('offline'),
      ),
    );

    await tester.tap(find.byKey(const Key('caller-checkin-member-u3')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('caller-checkin-submit')));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not mark today\'s Reading. Try again.'),
      findsOneWidget,
    );
    expect(find.text('Mark reading for 1 person'), findsOneWidget);
  });

  testWidgets('a refused app check says so and keeps the selection',
      (tester) async {
    await seedAttendanceMembers();
    await pumpCard(
      tester,
      callCheckinService: CallCheckinService(
        invoker: (_) async => throw const AppCheckRefusedException(),
      ),
    );

    await tester.tap(find.byKey(const Key('caller-checkin-member-u3')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('caller-checkin-submit')));
    await tester.pumpAndSettle();

    expect(find.textContaining('couldn’t be verified'), findsOneWidget);
    expect(find.text('Mark reading for 1 person'), findsOneWidget);
  });
}
