/// The real app with made-up data, for looking at web pages without Firebase.
/// Never shipped. `tool/web_screenshot.js` builds it and takes screenshots; to
/// click through it yourself:
///
///     flutter run -d chrome -t tool/web_preview.dart
///
/// The URL picks the scenario:
///   ?as=member  Sam Rivera, two readings behind, in the group Morning Light
///   ?as=caller  the same, and Sam leads today's group call
///   ?as=owner   the same, and Sam owns the group
///   ?as=new     signed in, with no plan and no group yet
///   ?as=guest   reading without an account
///   ?as=out     signed out
///   ?as=circle  a member, with a second group and public groups to find
///   ?as=owner   the same, and Sam owns Morning Light, with one invite pending
///   ?as=rest    the same as member, on a day without a reading
///   ?as=ended   the same, after the plan's last day
///   ?as=sync    the same, and marking a reading asks the one-time question
///   ?as=finished  the same, with the New Testament just finished
///   &read=1     today is already read
///   &lang=es    in Spanish
/// Changes last until the page is reloaded. Anything that needs a Cloud
/// Function, such as sending a nudge, fails here.
library;

import 'package:bible_read/main.dart';
import 'package:bible_read/models/group_call_schedule.dart';
import 'package:bible_read/models/group_plan_config.dart';
import 'package:bible_read/models/group_schedule.dart';
import 'package:bible_read/models/lap_coverage.dart';
import 'package:bible_read/models/read_through.dart';
import 'package:bible_read/models/reading_plan.dart';
import 'package:bible_read/models/reading_plan_progress.dart';
import 'package:bible_read/models/schedule_mode.dart';
import 'package:bible_read/pages/join_by_code_page.dart';
import 'package:bible_read/services/catch_up_engine.dart';
import 'package:bible_read/services/group_service.dart';
import 'package:bible_read/services/locale_service.dart';
import 'package:bible_read/services/reference_parser.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:mocktail/mocktail.dart' show Fake;

const _sam = 'sam';
const _groupId = 'morning-light';
const _circle = {
  _sam: 'Sam Rivera',
  'elias': 'Elias',
  'naomi': 'Naomi',
  'ruth': 'Ruth',
  'lydia': 'Lydia',
};

/// The mock's default photo is a picture on someone else's server.
// ignore: must_be_immutable
class _User extends MockUser {
  _User({super.uid, super.isAnonymous, super.displayName, super.email});

  @override
  String? get photoURL => null;
}

class _NoMessaging extends Fake implements FirebaseMessaging {}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  WidgetsApp.debugAllowBannerOverride = false;
  final query = Uri.base.queryParameters;
  final scenario = query['as'] ?? 'member';
  if (query['lang'] case final lang?) {
    await LocaleService.set(Locale(lang));
  }

  final guest = scenario == 'guest';
  final auth = MockFirebaseAuth(
    signedIn: scenario != 'out',
    mockUser: _User(
      uid: _sam,
      isAnonymous: guest,
      displayName: guest ? null : _circle[_sam],
      email: guest ? null : 'sam@example.com',
    ),
  );
  final firestore = FakeFirebaseFirestore();
  await _Seeder(firestore, readToday: query['read'] == '1').seed(scenario);

  useWebUrls();
  SemanticsBinding.instance.ensureSemantics();
  // Invite links, wired as in main.dart: /f/?as=member#c=K7M4QD
  incomingLinkHandler = IncomingLinkHandler(
    auth: auth,
    pageBuilder: (code) => JoinByCodePage(
      initialCode: code,
      groupService: GroupService(firestore: firestore),
      auth: auth,
    ),
  );
  final url = Uri.base;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    auth.authStateChanges().listen((user) {
      if (user != null) incomingLinkHandler.onSignedIn();
    });
    incomingLinkHandler.handleUri(url);
  });
  runApp(
    MyApp(
      firestore: firestore,
      auth: auth,
      messaging: _NoMessaging(),
    ),
  );
}

class _Seeder {
  _Seeder(this.db, {required this.readToday});

  final FirebaseFirestore db;
  final bool readToday;
  final DateTime today = DateUtils.dateOnly(DateTime.now());

  DocumentReference<Map<String, dynamic>> get _user =>
      db.collection('users').doc(_sam);
  DocumentReference<Map<String, dynamic>> get _group =>
      db.collection('groups').doc(_groupId);

  Future<void> seed(String scenario) async {
    if (scenario == 'out') return;
    if (readToday) await _markRead(today);
    if (scenario == 'guest') return _seedPlan();
    await _user.set({'displayName': _circle[_sam]});
    await _user.collection('settings').doc('general').set({
      'syncPromptAnswered': scenario != 'sync',
      'autoMarkPlanRead': scenario != 'sync',
      'pinnedReadingId': 'plan:bible-in-a-year',
    });
    if (scenario == 'new') return;
    final rest = scenario == 'rest';
    await _seedPlan(rest: rest, ended: scenario == 'ended');
    await _seedDaysRead();
    await _user.collection('summary').doc('data').set({'streak': 23});
    await _seedLibrary(justFinished: scenario == 'finished');
    await _seedGroup(
      owner: scenario == 'owner' ? _sam : 'elias',
      rest: rest,
    );
    if (scenario == 'caller') {
      await _group.collection('private').doc('callSchedule').set({
        '${today.weekday}': const CallerSlot(
          time: TimeOfDay(hour: 7, minute: 30),
          callerUid: _sam,
        ).toMap(),
      });
    }
    if (scenario == 'circle' || scenario == 'owner') await _seedMoreGroups();
    if (scenario == 'owner') await _seedOwnership();
  }

  /// A second group of Sam's, and three public ones to find.
  Future<void> _seedMoreGroups() async {
    final table = db.collection('groups').doc('sunday-table');
    await table.set({
      'name': 'Sunday Table',
      'ownerUid': 'ana',
      'memberCount': 3,
      'isPublic': false,
    });
    await table.collection('private').doc('code').set({'code': 'H3X9PB'});
    await db.collection('joinCodes').doc('H3X9PB').set({'groupId': table.id});
    for (final (n, MapEntry(key: uid, value: name)) in const {
      _sam: 'Sam Rivera',
      'ana': 'Ana',
      'jonah': 'Jonah',
    }.entries.indexed) {
      await table.collection('members').doc(uid).set({
        'uid': uid,
        'name': name,
        'role': uid == 'ana' ? 'owner' : 'member',
      });
      if (uid == _sam) continue;
      final day = _shift(uid == 'ana' ? 0 : -1);
      await table
          .collection('read_log')
          .doc(CatchUpEngine.dateId(day))
          .collection('entries')
          .doc(uid)
          .set({
        'uid': uid,
        'groupId': table.id,
        'dateId': CatchUpEngine.dateId(day),
        'name': name,
        'timestamp': Timestamp.fromDate(day.add(Duration(hours: 5 + n))),
      });
    }

    for (final (name, book, members) in const [
      ('Dawn Readers', 'Psalms', 12),
      ('Gospel Walk', 'Mark', 7),
      ('Evening Chapter', 'Proverbs', 4),
    ]) {
      await db.collection('groups').doc(name.replaceAll(' ', '-')).set({
        'name': name,
        'ownerUid': 'someone',
        'memberCount': members,
        'isPublic': true,
        'planConfig': GroupPlanDraft(
          books: [book],
          startRef: '$book 1',
          mode: ScheduleMode.chaptersPerDay,
          chaptersPerDay: 1,
          startDate: today,
          endDate: _shift(30),
          weekdays: const [1, 2, 3, 4, 5],
          bookBoundary: false,
          dayOverrides: const {},
        ).toFirestore(),
      });
    }
    // A code for a group Sam is not in yet.
    const dawn = 'Dawn-Readers';
    await db.collection('groups/$dawn/private').doc('code').set(
      {'code': 'R5T8WN'},
    );
    await db.collection('joinCodes').doc('R5T8WN').set({'groupId': dawn});
  }

  Future<void> _seedOwnership() async {
    const time = TimeOfDay(hour: 7, minute: 30);
    await _group.collection('private').doc('callSchedule').set({
      '${DateTime.monday}':
          const CallerSlot(time: time, callerUid: 'elias').toMap(),
      '${DateTime.tuesday}':
          const CallerSlot(time: time, callerUid: 'naomi').toMap(),
      '${DateTime.thursday}':
          const CallerSlot(time: time, callerUid: _sam).toMap(),
      '${DateTime.friday}':
          const CallerSlot(time: time, callerUid: 'ruth').toMap(),
    });
    await _group.update({'ownerUid': _sam});
    await _group.collection('members').doc(_sam).update({'role': 'owner'});
    await _group.collection('members').doc('elias').update({'role': 'admin'});
    await _group.collection('invites').doc('mara').set({
      'groupId': _groupId,
      'groupName': 'Morning Light',
      'senderUid': _sam,
      'senderName': 'Sam Rivera',
      'recipientUid': 'Mara',
      'timestamp': Timestamp.fromDate(today),
    });
  }

  /// Four Old Testament chapters and one New every weekday. Today is reading
  /// 214 of 260 and the two before it are missed.
  Future<void> _seedPlan({bool rest = false, bool ended = false}) async {
    final todayIndex = ended ? 259 : 213;
    List<String> chapters(Iterable<String> books) => [
          for (final book in books)
            for (var c = 1; c <= ReferenceParser.chapterCount(book)!; c++)
              '$book $c',
        ];
    final old = chapters(ReferenceParser.allBooks.take(39));
    final newer = chapters(ReferenceParser.allBooks.skip(39));

    final dates = _readingDays(
      before: ended ? 260 : todayIndex,
      after: ended ? 0 : 46,
      withToday: !rest && !ended,
    );
    final start = dates.first;
    final plan = ReadingPlan(
      id: 'bible-in-a-year',
      title: 'Bible in a Year',
      description: 'Four Old Testament chapters and one New, every weekday',
      durationDays: dates.length,
      tags: const [],
      schedule: [
        for (final (i, date) in dates.indexed)
          ReadingPlanDay(
            day: _daysBetween(start, date) + 1,
            readings: [...old.skip(i * 4).take(4), newer[i]],
          ),
      ],
    );
    await db.collection('custom_plans').doc(plan.id).set({
      ...plan.toJson(),
      'userId': _sam,
    });
    final progress = UserPlanProgress(
      planId: plan.id,
      userId: _sam,
      startDate: start,
      completedDays: [
        if (rest || ended) ...[
          // The two missed ones are from the week before.
          for (final (i, day) in plan.schedule.indexed)
            if (i <= todayIndex && dates[i].isBefore(today))
              if (i != todayIndex - 8 && i != todayIndex - 6) day.day,
        ] else
          for (final day in plan.schedule.take(todayIndex - 2)) day.day,
      ],
    );
    await _user
        .collection('plan_progress')
        .doc(plan.id)
        .set(progress.toFirestore());
  }

  /// A 23-day streak up to yesterday.
  Future<void> _seedDaysRead() async {
    for (var i = 1; i <= 23; i++) {
      await _markRead(_shift(-i));
    }
  }

  Future<void> _markRead(DateTime day) =>
      _user.collection('reading').doc(CatchUpEngine.dateId(day)).set({
        'read': true,
        'timestamp': Timestamp.fromDate(day.add(const Duration(hours: 7))),
      });

  /// Once through the whole Bible and a second time through the New
  /// Testament, now into Daniel and up to Hebrews.
  Future<void> _seedLibrary({bool justFinished = false}) async {
    var coverage = LapCoverage.empty;
    final books = ReferenceParser.allBooks;
    coverage = coverage.plus({
      for (final book in [
        ...books.take(26),
        ...books.skip(39).take(18),
      ])
        book: {
          for (var c = 1; c <= ReferenceParser.chapterCount(book)!; c++) c,
        },
      'Daniel': {1, 2},
    });
    await _user
        .collection('read_through_state')
        .doc('current')
        .set(coverage.toMap());

    Future<void> finished(
      String id,
      ReadThroughScope scope,
      int daysAgo, {
      int lap = 1,
      bool celebrated = true,
    }) =>
        _user.collection('read_throughs').doc(id).set({
          ...ReadThrough(
            id: id,
            scope: scope,
            completedAt: _shift(-daysAgo),
            source: ReadThroughSource.backfilled,
            lapNumber: lap,
            celebrated: celebrated,
            pairedOtId: scope == ReadThroughScope.wholeBible ? 'ot1' : null,
            pairedNtId: scope == ReadThroughScope.wholeBible ? 'nt1' : null,
          ).toFirestore(),
        });
    await finished('ot1', ReadThroughScope.oldTestament, 420);
    await finished('nt1', ReadThroughScope.newTestament, 420);
    await finished('whole1', ReadThroughScope.wholeBible, 420);
    await finished('nt2', ReadThroughScope.newTestament, 90, lap: 2);
    if (justFinished) {
      await finished(
        'nt3',
        ReadThroughScope.newTestament,
        0,
        lap: 3,
        celebrated: false,
      );
    }
  }

  /// Morning Light reads a chapter of Luke every weekday; today is Luke 14.
  Future<void> _seedGroup({required String owner, bool rest = false}) async {
    final dates = _readingDays(before: 13, after: 10, withToday: !rest);
    await _group.set({
      'name': 'Morning Light',
      'ownerUid': owner,
      'memberCount': _circle.length,
      'isPublic': false,
      'planConfig': GroupPlanDraft(
        books: const ['Luke'],
        startRef: 'Luke 1',
        mode: ScheduleMode.chaptersPerDay,
        chaptersPerDay: 1,
        startDate: dates.first,
        endDate: dates.last,
        weekdays: const [1, 2, 3, 4, 5],
        bookBoundary: false,
        dayOverrides: const {},
      ).toFirestore(),
    });
    await _group.collection('private').doc('code').set({'code': 'K7M4QD'});
    await db.collection('joinCodes').doc('K7M4QD').set({'groupId': _groupId});
    for (final MapEntry(key: uid, value: name) in _circle.entries) {
      await _group.collection('members').doc(uid).set({
        'uid': uid,
        'name': name,
        'role': uid == owner ? 'owner' : 'member',
        'joinedAt': Timestamp.fromDate(dates.first),
        'callerCheckIn': uid == 'naomi' || uid == 'ruth',
      });
    }

    for (final (i, date) in dates.indexed) {
      final dateId = CatchUpEngine.dateId(date);
      final reading = GroupSchedule(date: date, chapters: ['Luke ${i + 1}']);
      await _group
          .collection('schedule')
          .doc(dateId)
          .set(reading.toFirestore());
      if (date.isAfter(today)) continue;
      final isToday = date == today;
      for (final uid in _circle.keys) {
        // Today only some have read; Lydia read just the first few days.
        if (isToday && !['elias', 'naomi', 'ruth'].contains(uid)) continue;
        if (uid == 'lydia' && i > 3) continue;
        final entry = _group
            .collection('progress')
            .doc(dateId)
            .collection('entries')
            .doc(uid);
        await entry.set({
          'uid': uid,
          'groupId': _groupId,
          'dateId': dateId,
          'count': 1,
          'done': true,
        });
        await entry.collection('items').doc('0').set({'done': true});
      }
    }

    // The feed: who showed up, over the last twelve days.
    for (var i = 0; i < 12; i++) {
      final day = _shift(-i);
      for (final (n, uid) in ['elias', 'naomi', 'ruth'].indexed) {
        if (uid == 'ruth' && i.isOdd) continue;
        final entry = _group
            .collection('read_log')
            .doc(CatchUpEngine.dateId(day))
            .collection('entries')
            .doc(uid);
        await entry.set({
          'uid': uid,
          'groupId': _groupId,
          'dateId': CatchUpEngine.dateId(day),
          'name': _circle[uid],
          'timestamp':
              Timestamp.fromDate(day.add(Duration(hours: 6, minutes: 12 * n))),
          if (uid == 'naomi' && i == 1)
            'milestone': {
              'scope': ReadThroughScope.newTestament.id,
              'lapNumber': 1,
            },
        });
        if (n == 0) {
          await entry.collection('likes').doc('ruth').set({
            'uid': 'ruth',
            'name': 'Ruth',
            'timestamp': Timestamp.fromDate(day),
          });
        }
      }
    }
  }

  DateTime _shift(int days) =>
      DateTime(today.year, today.month, today.day + days);

  static int _daysBetween(DateTime a, DateTime b) =>
      DateTime.utc(b.year, b.month, b.day)
          .difference(DateTime.utc(a.year, a.month, a.day))
          .inDays;

  /// Weekdays around today: [before] of them, today, then [after] more. Today
  /// is always one, so the sample looks the same at the weekend.
  /// Leave it out with [withToday].
  List<DateTime> _readingDays({
    required int before,
    required int after,
    bool withToday = true,
  }) {
    List<DateTime> walk(int count, int step) {
      final days = <DateTime>[];
      for (var offset = step; days.length < count; offset += step) {
        final day = _shift(offset);
        if (day.weekday <= DateTime.friday) days.add(day);
      }
      return days;
    }

    return [
      ...walk(before, -1).reversed,
      if (withToday) today,
      ...walk(after, 1),
    ];
  }
}
