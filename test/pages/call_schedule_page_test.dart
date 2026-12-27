import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/models/group.dart';
import 'package:bible_read/models/group_call_schedule.dart';
import 'package:bible_read/pages/call_schedule_page.dart';
import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/services/group_service.dart';
import 'package:bible_read/services/vibration_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore firestore;
  late GroupService groupService;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    groupService = GroupService(firestore: firestore);
    ErrorLogger.muteForTest = true;
    await firestore.collection('groups').doc('g1').set({
      'name': 'Study',
      'ownerUid': 'u1',
    });
    await firestore
        .collection('groups')
        .doc('g1')
        .collection('members')
        .doc('u1')
        .set({'uid': 'u1', 'name': 'Owner', 'role': 'owner'});
    await firestore
        .collection('groups')
        .doc('g1')
        .collection('members')
        .doc('u2')
        .set({'uid': 'u2', 'name': 'Alice', 'role': 'member'});
  });

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CallSchedulePage(
          group: const Group(id: 'g1', name: 'Study', ownerUid: 'u1'),
          groupService: groupService,
          vibrationService: const VibrationService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('owner assigns a caller to a weekday and saves', (tester) async {
    await pumpPage(tester);

    expect(find.text('Monday'), findsOneWidget);

    final mondayPicker = find.byKey(const Key('call-schedule-caller-1'));
    await tester.ensureVisible(mondayPicker);
    await tester.tap(mondayPicker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alice').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('call-schedule-save')));
    await tester.pumpAndSettle();

    final root = await firestore.collection('groups').doc('g1').get();
    expect(root.data()?['callRemindersEnabled'], isTrue);
    expect(root.data()?.containsKey('callSchedule'), isFalse);
    final doc = await firestore
        .collection('groups')
        .doc('g1')
        .collection('private')
        .doc('callSchedule')
        .get();
    expect(
      GroupCallSchedule.fromMap(doc.data()),
      const GroupCallSchedule(slots: {
        DateTime.monday: CallerSlot(
          time: TimeOfDay(hour: 19, minute: 0),
          callerUid: 'u2',
        ),
      }),
    );
  });
}
