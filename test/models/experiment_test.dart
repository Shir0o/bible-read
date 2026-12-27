import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/models/experiment.dart';

void main() {
  test('parses enabled and the experiment window from Firestore data', () {
    final experiment = Experiment.fromFirestore('caller_reminders', {
      'enabled': true,
      'startDate': '2026-03-02',
      'endDate': '2026-03-15',
    });

    expect(experiment.id, 'caller_reminders');
    expect(experiment.enabled, isTrue);
    expect(experiment.startDate, DateTime.utc(2026, 3, 2));
    expect(experiment.endDate, DateTime.utc(2026, 3, 15));
  });

  test('is off by default when the document is missing or malformed', () {
    for (final data in <Map<String, dynamic>?>[
      null,
      const {},
      const {'enabled': false},
      const {'enabled': 'true'},
      const {'enabled': 1},
    ]) {
      final experiment = Experiment.fromFirestore('test_experiment', data);
      expect(experiment.enabled, isFalse, reason: 'for $data');
    }
  });

  test('keeps a running experiment without an end date', () {
    final experiment = Experiment.fromFirestore('test_experiment', {
      'enabled': true,
      'startDate': '2026-03-02',
    });

    expect(experiment.startDate, DateTime.utc(2026, 3, 2));
    expect(experiment.endDate, isNull);
  });

  test('ignores malformed dates without changing the switch', () {
    final experiment = Experiment.fromFirestore('test_experiment', {
      'enabled': true,
      'startDate': 'March 2nd',
      'endDate': 20260315,
    });

    expect(experiment.enabled, isTrue);
    expect(experiment.startDate, isNull);
    expect(experiment.endDate, isNull);
  });
}
