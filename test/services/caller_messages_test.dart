import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/services/caller_messages.dart';

void main() {
  test('joins today\'s Reading chapters', () {
    expect(
        CallerMessages.readingLine(['John 3', 'Psalm 23']), 'John 3, Psalm 23');
  });

  test('builds a Google Calendar link for the day and call time', () {
    final date = DateTime(2026, 3, 4, 15);
    final url = CallerMessages.calendarUrl(
      title: 'Study Bible reading call',
      details: 'Reading: John 3',
      date: date,
      time: const TimeOfDay(hour: 19, minute: 30),
    );

    expect(url.host, 'calendar.google.com');
    expect(url.path, '/calendar/render');
    expect(url.queryParameters['action'], 'TEMPLATE');
    expect(url.queryParameters['text'], 'Study Bible reading call');
    expect(url.queryParameters['details'], 'Reading: John 3');

    final start = DateTime(2026, 3, 4, 19, 30).toUtc();
    final end = start.add(const Duration(hours: 1));
    String stamp(DateTime t) {
      String two(int v) => v.toString().padLeft(2, '0');
      return '${t.year}${two(t.month)}${two(t.day)}T${two(t.hour)}${two(t.minute)}${two(t.second)}Z';
    }

    expect(
      url.queryParameters['dates'],
      '${stamp(start)}/${stamp(end)}',
    );
  });
}
