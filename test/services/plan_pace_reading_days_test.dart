// "Adjust pace" keeps readings on the plan's own reading days. January 2026
// starts on a Thursday; the 5th is a Monday.
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/models/group_schedule.dart';
import 'package:bible_read/models/reading_plan.dart';
import 'package:bible_read/models/reading_plan_progress.dart';
import 'package:bible_read/services/plan_pace.dart';

DateTime _jan(int d) => DateTime(2026, 1, d);

GroupSchedule _day(DateTime date, List<String> chapters) =>
    GroupSchedule(date: date, chapters: chapters);

/// One chapter `A n` on each date, numbered in order.
List<GroupSchedule> _on(Iterable<DateTime> dates) => [
      for (final (i, date) in dates.indexed) _day(date, ['A ${i + 1}']),
    ];

/// Two Monday-to-Friday weeks: Jan 5-9 and 12-16.
List<GroupSchedule> _weekdayPlan() => _on([
      for (var d = 5; d <= 16; d++)
        if (_jan(d).weekday <= DateTime.friday) _jan(d),
    ]);

Set<String> _ids(Iterable<DateTime> dates) =>
    {for (final d in dates) PlanPace.dateId(d)};

typedef _Adjust = List<GroupSchedule> Function(
    List<GroupSchedule> days, Set<String> done, DateTime today);

List<GroupSchedule> _stretch(
        List<GroupSchedule> days, Set<String> done, DateTime today) =>
    PlanPace.stretch(
      days: days,
      completedDateIds: done,
      resumeDate: PlanPace.resumeDate(days, done, today: today),
    );

List<GroupSchedule> _keepFinish(
        List<GroupSchedule> days, Set<String> done, DateTime today) =>
    PlanPace.redistribute(
      days: days,
      completedDateIds: done,
      resumeDate: PlanPace.resumeDate(days, done, today: today),
      finishDate: PlanPace.finishOf(days)!,
    );

_Adjust _perDay(int n) => (days, done, today) => PlanPace.byChaptersPerDay(
      days: days,
      completedDateIds: done,
      resumeDate: PlanPace.resumeDate(days, done, today: today),
      chaptersPerDay: n,
    );

List<String> _chapters(List<GroupSchedule> days) =>
    [for (final d in days) ...d.chapters];

/// Completed days are untouched, every unread reading is on its own date from
/// [today] on, and no chapter is lost or reordered.
void _expectSound(
  List<GroupSchedule> before,
  List<GroupSchedule> after,
  Set<String> done,
  DateTime today,
) {
  final ids = [for (final d in after) PlanPace.dateId(d.date)];
  expect(ids.toSet().length, ids.length, reason: 'duplicate date in $ids');
  List<String> read(List<GroupSchedule> days) => [
        for (final d in days)
          if (done.contains(PlanPace.dateId(d.date)))
            '${PlanPace.dateId(d.date)} ${d.chapters}',
      ];
  expect(read(after), read(before));
  final unread = [
    for (final d in after)
      if (!done.contains(PlanPace.dateId(d.date))) d,
  ];
  expect(unread.where((d) => d.date.isBefore(today)), isEmpty);
  expect(unread.where((d) => d.date.hour != 0), isEmpty);
  expect(
    _chapters(unread),
    _chapters([
      for (final d in before)
        if (!done.contains(PlanPace.dateId(d.date))) d,
    ]),
  );
}

void main() {
  final options = <String, _Adjust>{
    'stretch': _stretch,
    'keep the finish': _keepFinish,
    'chapters a day': _perDay(1),
  };

  for (final MapEntry(key: name, value: adjust) in options.entries) {
    group(name, () {
      test('a weekday plan is never put on a weekend or a completed day', () {
        // Mon 5 and Tue 6 missed, Wed 7 read, today Fri 9.
        final days = _weekdayPlan();
        final done = _ids([_jan(7)]);
        final after = adjust(days, done, _jan(9));
        _expectSound(days, after, done, _jan(9));
        expect(after.where((d) => d.date.weekday > DateTime.friday), isEmpty);
      });

      test('missed long ago with later days read', () {
        final days = _on([for (var d = 1; d <= 10; d++) _jan(d)]);
        final done = _ids([for (var d = 3; d <= 8; d++) _jan(d)]);
        final after = adjust(days, done, _jan(9));
        _expectSound(days, after, done, _jan(9));
      });

      test('a day read ahead is not overwritten', () {
        final days = _on([for (var d = 1; d <= 7; d++) _jan(d)]);
        final done = _ids([_jan(1), _jan(5)]);
        final after = adjust(days, done, _jan(4));
        _expectSound(days, after, done, _jan(4));
      });

      test('a plan already ended', () {
        final days = _weekdayPlan();
        final done = _ids([_jan(5)]);
        final after = adjust(days, done, DateTime(2026, 2, 7)); // Saturday
        _expectSound(days, after, done, DateTime(2026, 2, 7));
        expect(after.where((d) => d.date.weekday > DateTime.friday), isEmpty);
      });

      test('a weekly plan stays weekly', () {
        final days = _on([_jan(5), _jan(12), _jan(19), _jan(26)]);
        final after = adjust(days, {}, _jan(14));
        _expectSound(days, after, {}, _jan(14));
        expect(after.map((d) => d.date.weekday).toSet(), {DateTime.monday});
      });

      // Meaningful where the clocks change, e.g. TZ=America/New_York.
      test('a clock change does not shift a date', () {
        final days = _on([
          for (var d = 0; d < 7; d++) DateTime(2026, 10, 28 + d),
        ]);
        final today = DateTime(2026, 10, 31);
        final after = adjust(days, {}, today);
        _expectSound(days, after, {}, today);
      });

      test('adjusted twice stays on reading days with nothing lost', () {
        final days = _weekdayPlan();
        final done = _ids([_jan(5)]);
        final once = adjust(days, done, _jan(8));
        final twice = adjust(once, done, _jan(13));
        _expectSound(once, twice, done, _jan(13));
        expect(twice.where((d) => d.date.weekday > DateTime.friday), isEmpty);
        expect(_chapters(twice), _chapters(days));
      });
    });
  }

  test('stretch fills the reading days in order from today', () {
    final days = _weekdayPlan().take(5).toList();
    final after = _stretch(days, _ids([_jan(7)]), _jan(9));
    expect({
      for (final d in after) d.date.day: d.chapters.single
    }, {
      7: 'A 3',
      9: 'A 1',
      12: 'A 2',
      13: 'A 4',
      14: 'A 5',
    });
  });

  test('keep the finish keeps the finish', () {
    final after = _keepFinish(_weekdayPlan(), _ids([_jan(5)]), _jan(13));
    expect(PlanPace.finishOf(after), _jan(16));
  });

  test('keep the finish past the finish uses the next reading day', () {
    final days = _weekdayPlan();
    final after = _keepFinish(days, {}, _jan(17)); // Saturday
    expect(after.single.date, _jan(19));
    expect(after.single.chapters, _chapters(days));
  });

  test('a short daily plan stays daily', () {
    // Thu-Sat, nothing read, today Sunday.
    final days = _on([_jan(1), _jan(2), _jan(3)]);
    final after = _stretch(days, {}, _jan(4));
    expect(after.map((d) => d.date), [_jan(4), _jan(5), _jan(6)]);
  });

  test('a personal plan gets distinct day numbers clear of completed days', () {
    // Starts before the March clock change so day numbers cross it.
    final start = DateTime(2026, 3, 6);
    final plan = ReadingPlan(
      id: 'p1',
      title: 'Test',
      description: '',
      durationDays: 7,
      tags: const [],
      schedule: List.generate(
        7,
        (i) => ReadingPlanDay(day: i + 1, readings: ['A ${i + 1}']),
      ),
    );
    final progress = UserPlanProgress(
      planId: 'p1',
      userId: 'u1',
      startDate: start,
      completedDays: const [3],
    );
    final days = PlanPace.datedPersonalSchedule(plan, start);
    final done = PlanPace.personalCompletedDateIds(plan, progress);
    final updated = PlanPace.withAdjustedSchedule(
      plan,
      start,
      _stretch(days, done, DateTime(2026, 3, 9)),
    );
    expect(updated.schedule.map((d) => d.day), [3, 4, 5, 6, 7, 8, 9]);
    expect(updated.schedule.first.readings, ['A 3']);
  });
}
