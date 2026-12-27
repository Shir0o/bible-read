import 'package:bible_read/l10n/app_localizations.dart';
import 'package:bible_read/models/group_schedule.dart';
import 'package:bible_read/models/reading_plan.dart';
import 'package:bible_read/models/reading_plan_progress.dart';
import 'package:bible_read/pages/adjust_pace_page.dart';
import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/services/plan_pace.dart';
import 'package:bible_read/services/vibration_service.dart';
import 'package:bible_read/widgets/group_plan_keys.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_remap_group_service.dart';

class _StubVibrationService extends VibrationService {
  const _StubVibrationService();
  @override
  Future<void> lightImpact() async {}
}

/// Seven daily Luke readings from Jan 1; today is Jan 5.
final _plan = ReadingPlan(
  id: 'p1',
  title: 'Luke',
  description: '',
  durationDays: 7,
  tags: const [],
  schedule: List.generate(
    7,
    (i) => ReadingPlanDay(day: i + 1, readings: ['Luke ${i + 1}']),
  ),
);
final List<GroupSchedule> _days =
    PlanPace.datedPersonalSchedule(_plan, DateTime(2026, 1, 1));
final _today = DateTime(2026, 1, 5);
const _read = {'2026-01-01', '2026-01-02'};

late FakeFirebaseFirestore _firestore;
bool _functionDown = false;
bool? _applied;

Future<void> _open(
  WidgetTester tester, {
  Set<String> completed = _read,
  Locale locale = const Locale('en'),
  bool personal = false,
  String Function(AppLocalizations l10n)? option,
}) async {
  _applied = null;
  _firestore = FakeFirebaseFirestore();
  final group = _firestore.collection('groups').doc('g1');
  await group.set({'ownerUid': 'u1', 'name': 'Study'});
  for (final day in _days) {
    await group
        .collection('schedule')
        .doc(PlanPace.dateId(day.date))
        .set(day.toFirestore());
  }
  tester.view.physicalSize = const Size(1000, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: ElevatedButton(
            onPressed: () async {
              _applied = personal
                  ? await adjustPersonalPace(
                      context,
                      firestore: _firestore,
                      uid: 'u1',
                      plan: _plan,
                      progress: UserPlanProgress(
                        planId: 'p1',
                        userId: 'u1',
                        startDate: DateTime(2026, 1, 1),
                        completedDays: const [1, 2],
                      ),
                      today: _today,
                      vibrationService: const _StubVibrationService(),
                    )
                  : await adjustSharedPace(
                      context,
                      firestore: _firestore,
                      uid: 'u1',
                      groupId: 'g1',
                      groupService: FakeRemapGroupService(firestore: _firestore)
                        ..onCall = () async {
                          if (_functionDown) throw Exception('unavailable');
                        },
                      schedule: _days,
                      completedDateIds: completed,
                      daysBehind: 4 - completed.length,
                      today: _today,
                      vibrationService: const _StubVibrationService(),
                    );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
  final l10n = lookupAppLocalizations(locale);
  await tester
      .tap(find.text((option ?? (l10n) => l10n.adjustPaceStretchTitle)(l10n)));
  await tester.pumpAndSettle();
  await tester.tap(find.text(l10n.adjustPacePreviewChanges));
  await tester.pumpAndSettle();
  await tester.tap(find.text(l10n.adjustPaceConfirm));
  await tester.pumpAndSettle();
}

Future<List<String>> _scheduleIds() async => (await _firestore
        .collection('groups')
        .doc('g1')
        .collection('schedule')
        .get())
    .docs
    .map((d) => d.id)
    .toList()
  ..sort();

final _dialog = find.byKey(GroupPlanKeys.rebuildConfirmDialog);

Finder _inDialog(String text) =>
    find.descendant(of: _dialog, matching: find.textContaining(text));

void main() {
  setUp(() {
    ErrorLogger.muteForTest = true;
    _functionDown = false;
  });

  testWidgets('a group Reschedule asks first and Cancel writes nothing',
      (tester) async {
    await _open(tester);

    expect(_dialog, findsOneWidget);
    expect(find.text('Reschedule for everyone?'), findsOneWidget);
    expect(_inDialog('picks up at Luke 3, with 5 reading days left'),
        findsOneWidget);
    expect(_inDialog('finishing Jan 9'), findsOneWidget);
    expect(_inDialog('everyone in the group'), findsOneWidget);
    expect(find.text('Chapters already read stay marked, like Luke 1.'),
        findsOneWidget);
    expect(_inDialog('Jeremiah'), findsNothing);
    expect(_inDialog('leave the plan'), findsNothing);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(_applied, isFalse);
    expect(await _scheduleIds(), [for (var d = 1; d <= 7; d++) '2026-01-0$d']);
    final group = await _firestore.collection('groups').doc('g1').get();
    expect(group.data()!.containsKey('planConfig'), isFalse);
  });

  testWidgets('confirming reschedules the group', (tester) async {
    await _open(tester);

    await tester.tap(find.byKey(GroupPlanKeys.rebuildConfirmAccept));
    await tester.pumpAndSettle();

    expect(_applied, isTrue);
    expect(await _scheduleIds(), contains('2026-01-09'));
    expect(find.text('Rescheduled group plan'), findsOneWidget);
  });

  testWidgets('a failed Reschedule says so and changes nothing',
      (tester) async {
    _functionDown = true;
    await _open(tester);

    await tester.tap(find.byKey(GroupPlanKeys.rebuildConfirmAccept));
    await tester.pumpAndSettle();

    expect(_applied, isFalse);
    expect(
        find.text('Failed to adjust pace. Please try again.'), findsOneWidget);
    expect(await _scheduleIds(), [for (var d = 1; d <= 7; d++) '2026-01-0$d']);
  });

  final options = <String, String Function(AppLocalizations)>{
    'Stretch': (l10n) => l10n.adjustPaceStretchTitle,
    'Keep the finish': (l10n) => l10n.adjustPaceKeepFinishTitle,
    'Chapters a day': (l10n) => l10n.adjustPaceChaptersTitle,
    'Begin again': (l10n) => l10n.adjustPaceBeginAgainTitle,
  };
  for (final MapEntry(key: name, value: option) in options.entries) {
    testWidgets('$name promises that marks stay', (tester) async {
      await _open(tester, option: option);

      expect(_inDialog('stay marked, like Luke 1.'), findsOneWidget);
    });
  }

  testWidgets('no example chapter when the owner has read nothing',
      (tester) async {
    await _open(tester, completed: const {});

    expect(_inDialog('picks up at Luke 1'), findsOneWidget);
    expect(find.text('Chapters already read stay marked.'), findsOneWidget);
  });

  testWidgets('speaks Spanish', (tester) async {
    await _open(tester, locale: const Locale('es'));

    expect(find.text('¿Reprogramar para todos?'), findsOneWidget);
    expect(_inDialog('El plan continúa en Lucas 3'), findsOneWidget);
    expect(_inDialog('5 días de lectura'), findsOneWidget);
    expect(find.text('Los capítulos ya leídos siguen marcados, como Lucas 1.'),
        findsOneWidget);
    expect(find.text('Reprogramar'), findsOneWidget);
  });

  testWidgets('a personal Adjust pace is applied without it', (tester) async {
    await _open(tester, personal: true);

    expect(_dialog, findsNothing);
    expect(_applied, isTrue);
  });
}
