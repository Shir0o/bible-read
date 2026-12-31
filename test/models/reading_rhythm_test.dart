import 'package:bible_read/models/reading_rhythm.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // A Thursday.
  final today = DateTime(2026, 12, 31);
  DateTime daysAgo(int days) => DateTime(2026, 12, 31 - days);

  /// The last [days.length] days, the last one today, marked at these minutes.
  ReadingRhythm at(List<int> minutes) => ReadingRhythm.from({
        for (var i = 0; i < minutes.length; i++)
          daysAgo(i): daysAgo(i).add(Duration(minutes: minutes[i])),
      }, today: today);

  ReadingRhythm on(Iterable<DateTime> days) =>
      ReadingRhythm.from({for (final day in days) day: null}, today: today);

  group('usual time', () {
    test('is the middle of when most marks gather, to the quarter hour', () {
      final rhythm = at([
        for (var i = 0; i < 9; i++) 21 * 60 + 5 + 3 * i,
        7 * 60,
        12 * 60,
      ]);

      expect(rhythm.usualMinute, 21 * 60 + 15);
      expect(rhythm.timesVary, isFalse);
      expect(rhythm.reminderMinute, 21 * 60);
    });

    test('holds together across midnight', () {
      final rhythm = at([
        for (var i = 0; i < 5; i++) 23 * 60 + 50,
        for (var i = 0; i < 4; i++) 10,
      ]);

      expect(rhythm.usualMinute, 23 * 60 + 45);
    });

    test('is not named when marks are spread out', () {
      final rhythm = at([
        for (var i = 0; i < 9; i++) [6, 12, 21][i % 3] * 60,
      ]);

      expect(rhythm.usualMinute, isNull);
      expect(rhythm.reminderMinute, isNull);
      expect(rhythm.timesVary, isTrue);
    });

    test('waits for a week of marks with a time', () {
      final rhythm = ReadingRhythm.from({
        for (var i = 0; i < 20; i++)
          daysAgo(i): i < 6 ? daysAgo(i).add(const Duration(hours: 7)) : null,
      }, today: today);

      expect(rhythm.isNew, isFalse);
      expect(rhythm.usualMinute, isNull);
      expect(rhythm.timesVary, isFalse);
    });

    test('a reminder is in time up to 45 minutes before it', () {
      final rhythm = at(List.filled(7, 21 * 60));

      expect(rhythm.remindsInTime(20 * 60 + 45), isTrue);
      expect(rhythm.remindsInTime(20 * 60 + 15), isTrue);
      expect(rhythm.remindsInTime(20 * 60), isFalse);
      expect(rhythm.remindsInTime(21 * 60 + 5), isFalse);
    });
  });

  group('days a week', () {
    test('looks at the last eight weeks', () {
      final rhythm = on([
        for (var i = 0; i < 100; i++)
          if (daysAgo(i).weekday
              case DateTime.sunday || DateTime.wednesday)
            daysAgo(i),
      ]);

      expect(rhythm.daysPerWeek, 2);
      expect(rhythm.weekdays, [1, 0, 0, 1, 0, 0, 0]);
      expect(rhythm.steadiest, [0, 3]);
      expect(rhythm.since, isNull);
    });

    test('names no steadiest day when most tie', () {
      final rhythm = on([
        for (var i = 0; i < 56; i++)
          if (daysAgo(i).weekday != DateTime.saturday) daysAgo(i),
      ]);

      expect(rhythm.daysPerWeek, 6);
      expect(rhythm.everyDay, isFalse);
      expect(rhythm.steadiest, isEmpty);
    });

    test('does not count an unmarked today as missed', () {
      final rhythm = on([for (var i = 1; i <= 10; i++) daysAgo(i)]);

      expect(rhythm.everyDay, isTrue);
      expect(rhythm.daysPerWeek, 7);
      expect(rhythm.since, DateTime(2026, 12, 21));
    });
  });

  group('best month', () {
    List<DateTime> month(int month, int days) =>
        [for (var i = 1; i <= days; i++) DateTime(2026, month, i)];

    test('is the month with the most days, the later one on a tie', () {
      final rhythm = on([...month(10, 20), ...month(11, 20), ...month(12, 5)]);

      expect(rhythm.bestMonth, DateTime(2026, 11));
      expect(rhythm.bestMonthDays, 20);
      expect(rhythm.bestIsThisMonth, isFalse);
      expect(rhythm.thisMonthDays, 5);
    });

    test('can be this month', () {
      final rhythm = on([...month(11, 4), ...month(12, 9)]);

      expect(rhythm.bestMonth, DateTime(2026, 12));
      expect(rhythm.bestIsThisMonth, isTrue);
    });

    test('needs another month to compare with', () {
      expect(on(month(12, 9)).bestMonth, isNull);
    });
  });

  test('a reader is new for their first six days', () {
    expect(on([]).isNew, isTrue);
    expect(on([]).daysShownUp, 0);
    expect(on([for (var i = 0; i < 6; i++) daysAgo(i)]).isNew, isTrue);
    expect(on([for (var i = 0; i < 7; i++) daysAgo(i)]).isNew, isFalse);
  });

  test('days after today are ignored', () {
    expect(on([today, DateTime(2027)]).daysShownUp, 1);
  });
}
