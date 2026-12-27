import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/models/group_call_schedule.dart';

void main() {
  test('serializes and restores slots per weekday', () {
    const schedule = GroupCallSchedule(
      slots: {
        DateTime.monday: CallerSlot(
          time: TimeOfDay(hour: 19, minute: 30),
          callerUid: 'u1',
        ),
        DateTime.sunday: CallerSlot(
          time: TimeOfDay(hour: 9, minute: 5),
          callerUid: 'u2',
        ),
      },
    );

    final restored = GroupCallSchedule.fromMap(schedule.toMap());

    expect(restored, equals(schedule));
    expect(restored.slotForWeekday(DateTime.monday)?.callerUid, 'u1');
    expect(restored.slotForWeekday(DateTime.monday)?.time,
        const TimeOfDay(hour: 19, minute: 30));
    expect(restored.slotForWeekday(DateTime.sunday)?.time,
        const TimeOfDay(hour: 9, minute: 5));
    expect(restored.slotForWeekday(DateTime.tuesday), isNull);
  });

  test('parses missing or malformed map as empty', () {
    expect(GroupCallSchedule.fromMap(null).isEmpty, isTrue);
    expect(GroupCallSchedule.fromMap(const {}).isEmpty, isTrue);
    expect(
      GroupCallSchedule.fromMap(const {
        '1': {'time': 'not-a-time', 'callerUid': 'u1'},
      }).isEmpty,
      isTrue,
    );
  });

  test('ignores slots without a valid caller', () {
    final schedule = GroupCallSchedule.fromMap(const {
      '1': {'time': '19:00', 'callerUid': null},
      '2': {'time': '19:00', 'callerUid': 'u2'},
    });
    expect(schedule.slotForWeekday(DateTime.monday), isNull);
    expect(schedule.slotForWeekday(DateTime.tuesday)?.callerUid, 'u2');
  });

  test('toMap omits unassigned weekdays and empty schedule serializes empty',
      () {
    const schedule = GroupCallSchedule(
      slots: {
        DateTime.friday: CallerSlot(
          time: TimeOfDay(hour: 18, minute: 0),
          callerUid: 'u9',
        ),
      },
    );
    expect(schedule.toMap(), {
      '5': {'time': '18:00', 'callerUid': 'u9'},
    });
    expect(GroupCallSchedule.empty.toMap(), isEmpty);
    expect(GroupCallSchedule.empty.isEmpty, isTrue);
  });

  test('withSlot adds, replaces, and removes a weekday', () {
    const base = GroupCallSchedule.empty;
    final withMonday = base.withSlot(
      DateTime.monday,
      const CallerSlot(time: TimeOfDay(hour: 19, minute: 0), callerUid: 'u1'),
    );
    expect(withMonday.slotForWeekday(DateTime.monday)?.callerUid, 'u1');

    final replaced = withMonday.withSlot(
      DateTime.monday,
      const CallerSlot(time: TimeOfDay(hour: 20, minute: 0), callerUid: 'u2'),
    );
    expect(replaced.slotForWeekday(DateTime.monday)?.callerUid, 'u2');

    final removed = replaced.withSlot(DateTime.monday, null);
    expect(removed.isEmpty, isTrue);
  });
}
