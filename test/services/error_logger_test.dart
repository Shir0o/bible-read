import 'package:bible_read/services/error_logger.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/src/pigeon/mocks.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockCrashlytics extends Mock implements FirebaseCrashlytics {}

class _EmptyFirebasePlatform extends FirebasePlatform {
  @override
  List<FirebaseAppPlatform> get apps => [];

  @override
  FirebaseAppPlatform app([String name = defaultFirebaseAppName]) {
    throw UnimplementedError();
  }

  @override
  Future<FirebaseAppPlatform> initializeApp({
    String? name,
    FirebaseOptions? options,
  }) {
    throw UnimplementedError();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();

  late MockCrashlytics mock;

  setUpAll(() async {
    await Firebase.initializeApp();
  });

  setUp(() {
    mock = MockCrashlytics();
    ErrorLogger.crashlytics = mock;
  });

  test('log calls Crashlytics.recordError', () async {
    final error = Exception('boom');
    final stack = StackTrace.current;

    when(
      () => mock.recordError(
        error,
        stack,
        reason: null,
        information: const [],
        printDetails: null,
        fatal: false,
      ),
    ).thenAnswer((_) async {});

    await ErrorLogger.log(error, stack);

    verify(
      () => mock.recordError(
        error,
        stack,
        reason: null,
        information: const [],
        printDetails: null,
        fatal: false,
      ),
    ).called(1);
  });

  test('logFatal records the error as fatal', () async {
    final error = Exception('uncaught');
    final stack = StackTrace.current;

    when(
      () => mock.recordError(
        error,
        stack,
        reason: null,
        information: const [],
        printDetails: null,
        fatal: true,
      ),
    ).thenAnswer((_) async {});

    await ErrorLogger.logFatal(error, stack);

    verify(
      () => mock.recordError(
        error,
        stack,
        reason: null,
        information: const [],
        printDetails: null,
        fatal: true,
      ),
    ).called(1);
  });

  test('log does not call Crashlytics when Firebase is uninitialized',
      () async {
    final original = Firebase.delegatePackingProperty;
    Firebase.delegatePackingProperty = _EmptyFirebasePlatform();
    // Clear the crashlytics mock to simulate uninitialized state
    ErrorLogger.crashlytics = null;
    addTearDown(() {
      Firebase.delegatePackingProperty = original;
      // Restore the mock for other tests (though setUp runs before each test anyway)
      ErrorLogger.crashlytics = mock;
    });

    await ErrorLogger.log(Exception('boom'), StackTrace.current);

    verifyNever(
      () => mock.recordError(
        any(),
        any(),
        reason: any(named: 'reason'),
        information: any(named: 'information'),
        printDetails: any(named: 'printDetails'),
        fatal: any(named: 'fatal'),
      ),
    );
  });

  test('redact replaces emails and auth tokens', () {
    expect(
      ErrorLogger.redact(
        'user alice@example.com failed with Bearer abc.def-123 and '
        'Basic dXNlcjpwYXNz',
      ),
      'user [email] failed with [token] and [token]',
    );
  });

  test('log redacts emails in FirebaseAuthException-like errors', () async {
    final error = Exception(
      'FirebaseAuthException: user alice@example.com not found '
      '(Bearer secret-token)',
    );
    final stack = StackTrace.current;

    when(
      () => mock.recordError(
        any(),
        stack,
        reason: null,
        information: const [],
        printDetails: null,
        fatal: false,
      ),
    ).thenAnswer((_) async {});

    await ErrorLogger.log(error, stack);

    verify(
      () => mock.recordError(
        '[_Exception] Exception: FirebaseAuthException: user [email] not found '
        '([token])',
        stack,
        reason: null,
        information: const [],
        printDetails: null,
        fatal: false,
      ),
    ).called(1);
  });

  test('log swallows errors from Crashlytics.recordError', () async {
    final error = Exception('boom');
    final stack = StackTrace.current;

    when(
      () => mock.recordError(
        error,
        stack,
        reason: null,
        information: const [],
        printDetails: null,
        fatal: false,
      ),
    ).thenThrow(Exception('fail'));

    await expectLater(ErrorLogger.log(error, stack), completes);

    verify(
      () => mock.recordError(
        error,
        stack,
        reason: null,
        information: const [],
        printDetails: null,
        fatal: false,
      ),
    ).called(1);
  });
}
