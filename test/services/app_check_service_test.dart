import 'dart:async';

import 'package:bible_read/services/app_check_service.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

FirebaseFunctionsException _functionsError(String code) =>
    FirebaseFunctionsException(code: code, message: code);

void main() {
  group('start', () {
    testWidgets('returns after the timeout when activation hangs', (
      tester,
    ) async {
      final service = AppCheckService(
        activate: () => Completer<void>().future,
        retryDelays: const [],
      );
      final errors = <Object>[];
      var returned = false;
      unawaited(
        service
            .start(onFailure: (e, _) => errors.add(e))
            .then((_) => returned = true),
      );

      await tester.pump(const Duration(seconds: 4));

      expect(returned, isTrue);
      expect(service.isActive, isFalse);
      expect(errors.single, isA<TimeoutException>());
    });

    testWidgets('counts an activation that finishes after the timeout', (
      tester,
    ) async {
      final activation = Completer<void>();
      final service = AppCheckService(
        activate: () => activation.future,
        retryDelays: const [],
      );
      unawaited(service.start());
      await tester.pump(const Duration(seconds: 4));
      expect(service.isActive, isFalse);

      activation.complete();
      await tester.pump();

      expect(service.isActive, isTrue);
    });

    testWidgets('retries in the background and reports only once', (
      tester,
    ) async {
      var attempts = 0;
      final errors = <Object>[];
      final service = AppCheckService(
        activate: () async {
          attempts++;
          if (attempts < 3) throw StateError('no provider');
        },
        retryDelays: const [Duration(seconds: 5), Duration(seconds: 30)],
      );

      await service.start(onFailure: (e, _) => errors.add(e));
      expect(attempts, 1);
      expect(service.isActive, isFalse);

      await tester.pump(const Duration(seconds: 5));
      expect(attempts, 2);
      await tester.pump(const Duration(seconds: 30));
      expect(attempts, 3);
      expect(service.isActive, isTrue);
      expect(errors, hasLength(1));
    });

    test('does not retry once active', () async {
      var attempts = 0;
      final service = AppCheckService(
        activate: () async => attempts++,
        retryDelays: const [Duration.zero],
      );
      await service.start();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(service.isActive, isTrue);
      expect(attempts, 1);
    });
  });

  group('guard', () {
    test('a refused call gets a new token and one more attempt', () async {
      var calls = 0;
      var activations = 0;
      var refreshes = 0;
      final service = AppCheckService(
        activate: () async => activations++,
        refreshToken: () async => refreshes++,
      );

      final result = await service.guard(() async {
        calls++;
        if (calls == 1) throw _functionsError('unauthenticated');
        return 'ok';
      });

      expect(result, 'ok');
      expect(calls, 2);
      expect(activations, 1);
      expect(refreshes, 1);
    });

    test('a second refusal surfaces as AppCheckRefusedException', () async {
      var calls = 0;
      final service = AppCheckService(
        activate: () async => throw StateError('no provider'),
        refreshToken: () async {},
      );

      await expectLater(
        service.guard<void>(() async {
          calls++;
          throw _functionsError('unauthenticated');
        }),
        throwsA(isA<AppCheckRefusedException>()),
      );
      expect(calls, 2);
    });

    test('other failures pass through without a retry', () async {
      var calls = 0;
      final service = AppCheckService(
        activate: () async {},
        refreshToken: () async {},
      );

      await expectLater(
        service.guard<void>(() async {
          calls++;
          throw _functionsError('unavailable');
        }),
        throwsA(
          isA<FirebaseFunctionsException>()
              .having((e) => e.code, 'code', 'unavailable'),
        ),
      );
      expect(calls, 1);
    });
  });
}
