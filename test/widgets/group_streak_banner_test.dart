import 'package:bible_read/models/group.dart';
import 'package:bible_read/services/group_streak_service.dart';
import 'package:bible_read/services/read_log_service.dart';
import 'package:bible_read/widgets/group_streak_banner.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FailingStreakService extends GroupStreakService {
  _FailingStreakService() : super(firestore: FakeFirebaseFirestore());

  @override
  Stream<int> watchStreak(Group group, {required DateTime today}) =>
      Stream.error(StateError('read failed'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore firestore;
  late GroupStreakService service;
  final today = DateTime(2026, 3, 4); // Wednesday
  const group = Group(id: 'g1', name: 'Study', ownerUid: 'u1');

  String key(int day) => ReadLogService.dateKeyFor(DateTime(2026, 3, day));

  Future<void> seedReadLog(String uid, int day) async {
    final dateKey = key(day);
    await firestore
        .collection('groups')
        .doc('g1')
        .collection('read_log')
        .doc(dateKey)
        .collection('entries')
        .doc(uid)
        .set({
      'uid': uid,
      'groupId': 'g1',
      'dateId': dateKey,
      'name': uid == 'u1' ? 'Alice' : 'Bob',
      'timestamp': Timestamp.fromDate(DateTime(2026, 3, day, 8)),
    });
  }

  Future<void> pumpBanner(
    WidgetTester tester, {
    GroupStreakService? streakService,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GroupStreakBanner(
            group: group,
            today: today,
            streakService: streakService ?? service,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    service = GroupStreakService(firestore: firestore);
    await firestore.collection('groups').doc('g1').set({
      'name': 'Study',
      'ownerUid': 'u1',
    });
  });

  testWidgets('shows the aggregate days together without naming members',
      (tester) async {
    await seedReadLog('u1', 2);
    await seedReadLog('u2', 3);
    await seedReadLog('u1', 4);

    await pumpBanner(tester);

    expect(find.text('Group streak'), findsOneWidget);
    expect(find.text('3 days together'), findsOneWidget);
    expect(find.textContaining('Alice'), findsNothing);
    expect(find.textContaining('Bob'), findsNothing);
  });

  testWidgets('shows gentle start copy when there is no streak yet',
      (tester) async {
    await pumpBanner(tester);

    expect(find.text('Show up together to start a streak'), findsOneWidget);
    expect(find.text('Group streak'), findsOneWidget);
  });

  testWidgets('hides the banner instead of reporting zero when the read fails',
      (tester) async {
    await pumpBanner(tester, streakService: _FailingStreakService());
    await tester.pumpAndSettle();

    expect(find.text('Group streak'), findsNothing);
    expect(find.text('Show up together to start a streak'), findsNothing);
  });
}
