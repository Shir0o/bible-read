import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/services/call_checkin_service.dart';
import 'package:bible_read/services/error_logger.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ErrorLogger.muteForTest = true;
  });

  test('sends the group, date key, and deduplicated uids', () async {
    Map<String, dynamic>? payload;
    final service = CallCheckinService(
      invoker: (data) async {
        payload = data;
        return {
          'marked': ['u2'],
          'alreadyMarked': ['u3'],
          'skipped': ['u4'],
        };
      },
    );

    final result = await service.markAttendees(
      groupId: 'g1',
      date: DateTime(2026, 3, 4, 19, 30),
      uids: ['u2', 'u2', 'u3', 'u4'],
    );

    expect(payload, {
      'groupId': 'g1',
      'date': '2026-03-04',
      'uids': ['u2', 'u3', 'u4'],
    });
    expect(result.marked, ['u2']);
    expect(result.alreadyMarked, ['u3']);
    expect(result.skipped, ['u4']);
  });

  test('does not invoke the callable when no attendee is selected', () async {
    var called = false;
    final service = CallCheckinService(
      invoker: (_) async {
        called = true;
        return <String, dynamic>{};
      },
    );

    final result = await service.markAttendees(
      groupId: 'g1',
      date: DateTime(2026, 3, 4),
      uids: const [],
    );

    expect(called, isFalse);
    expect(result.marked, isEmpty);
    expect(result.alreadyMarked, isEmpty);
  });

  test('tolerates a response with missing lists', () {
    final result = CallCheckinResult.fromResponse({
      'marked': ['u2']
    });
    expect(result.marked, ['u2']);
    expect(result.alreadyMarked, isEmpty);
    expect(result.skipped, isEmpty);
    expect(CallCheckinResult.fromResponse(null).marked, isEmpty);
  });

  test('rethrows callable failures', () async {
    final service = CallCheckinService(
      invoker: (_) async => throw StateError('nope'),
    );

    expect(
      () => service.markAttendees(
        groupId: 'g1',
        date: DateTime(2026, 3, 4),
        uids: const ['u2'],
      ),
      throwsStateError,
    );
  });
}
