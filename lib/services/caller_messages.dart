import 'package:flutter/material.dart';

/// Pure helpers that turn a day's caller roster slot into the text to share
/// and a calendar link. No I/O, so both are easy to test.
class CallerMessages {
  CallerMessages._();

  /// Join today's Reading references into one line.
  static String readingLine(List<String> chapters) => chapters.join(', ');

  /// Google Calendar template link that adds the day's call to the caller's
  /// own calendar.
  static Uri calendarUrl({
    required String title,
    required String details,
    required DateTime date,
    required TimeOfDay time,
    Duration duration = const Duration(hours: 1),
  }) {
    final start = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    final end = start.add(duration);
    return Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': title,
      'dates': '${_calendarStamp(start)}/${_calendarStamp(end)}',
      'details': details,
    });
  }

  static String _calendarStamp(DateTime local) {
    final utc = local.toUtc();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${utc.year.toString().padLeft(4, '0')}'
        '${two(utc.month)}${two(utc.day)}T'
        '${two(utc.hour)}${two(utc.minute)}${two(utc.second)}Z';
  }
}
