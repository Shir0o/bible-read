import 'package:flutter/material.dart';

/// One weekday's caller assignment for a Group call.
class CallerSlot {
  /// Local time of day the Group call starts.
  final TimeOfDay time;

  /// UID of the member who is the caller for this weekday.
  final String callerUid;

  const CallerSlot({required this.time, required this.callerUid});

  /// Parses a slot from a Firestore map, returning null when malformed.
  static CallerSlot? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final time = raw['time'];
    final callerUid = raw['callerUid'];
    if (time is! String || callerUid is! String || callerUid.trim().isEmpty) {
      return null;
    }
    final parsedTime = _parseTime(time);
    if (parsedTime == null) return null;
    return CallerSlot(time: parsedTime, callerUid: callerUid.trim());
  }

  Map<String, dynamic> toMap() => {
        'time': _formatTime(time),
        'callerUid': callerUid,
      };

  static TimeOfDay? _parseTime(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  static String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CallerSlot && time == other.time && callerUid == other.callerUid;

  @override
  int get hashCode => time.hashCode ^ callerUid.hashCode;
}

/// A Group's weekly caller roster: one [CallerSlot] per weekday (1 = Monday
/// through 7 = Sunday). Weekdays with no caller are absent from [slots].
class GroupCallSchedule {
  /// Assigned slots keyed by [DateTime.weekday].
  final Map<int, CallerSlot> slots;

  const GroupCallSchedule({this.slots = const {}});

  /// No callers assigned.
  static const GroupCallSchedule empty = GroupCallSchedule();

  bool get isEmpty => slots.isEmpty;

  bool get isNotEmpty => slots.isNotEmpty;

  /// Reads a schedule from a Firestore map. Malformed entries are dropped.
  factory GroupCallSchedule.fromMap(Object? raw) {
    if (raw is! Map) return empty;
    final parsed = <int, CallerSlot>{};
    raw.forEach((key, value) {
      final weekday = int.tryParse('$key');
      if (weekday == null ||
          weekday < DateTime.monday ||
          weekday > DateTime.sunday) {
        return;
      }
      final slot = CallerSlot.fromMap(value);
      if (slot != null) parsed[weekday] = slot;
    });
    return GroupCallSchedule(slots: parsed);
  }

  /// Serializes the schedule for Firestore.
  Map<String, dynamic> toMap() => {
        for (final entry in slots.entries) '${entry.key}': entry.value.toMap(),
      };

  /// The slot assigned to [weekday] (1 = Monday .. 7 = Sunday), if any.
  CallerSlot? slotForWeekday(int weekday) => slots[weekday];

  /// The slot assigned to [date]'s weekday, if any.
  CallerSlot? slotForDate(DateTime date) => slots[date.weekday];

  /// Returns a copy with [weekday] set to [slot], or removed when null.
  GroupCallSchedule withSlot(int weekday, CallerSlot? slot) {
    final updated = Map<int, CallerSlot>.from(slots);
    if (slot == null) {
      updated.remove(weekday);
    } else {
      updated[weekday] = slot;
    }
    return GroupCallSchedule(slots: updated);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! GroupCallSchedule) return false;
    if (other.slots.length != slots.length) return false;
    for (final entry in slots.entries) {
      if (other.slots[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAllUnordered(
        slots.entries.map((e) => Object.hash(e.key, e.value)),
      );
}
