// ignore_for_file: subtype_of_sealed_class
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:bible_read/services/error_logger.dart';
import 'package:bible_read/services/experiment_service.dart';

class _MockFirebaseFirestore extends Mock implements FirebaseFirestore {}

class _MockCollectionReference extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

class _MockDocumentReference extends Mock
    implements DocumentReference<Map<String, dynamic>> {}

class _ThrowingFirestore extends FakeFirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    if (path == 'experiments') {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'forced failure',
      );
    }
    return super.collection(path);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ErrorLogger.muteForTest = true;
  });

  test('turns a test experiment on and off without a new release', () async {
    final firestore = FakeFirebaseFirestore();
    final service = ExperimentService(firestore: firestore);
    final ref = firestore.collection('experiments').doc('test_experiment');

    await ref.set({
      'enabled': true,
      'startDate': '2026-03-02',
      'endDate': '2026-03-15',
    });
    final on = await service.fetch('test_experiment');
    expect(on.enabled, isTrue);
    expect(on.startDate, DateTime.utc(2026, 3, 2));
    expect(on.endDate, DateTime.utc(2026, 3, 15));
    expect(await service.isEnabled('test_experiment'), isTrue);

    await ref.update({'enabled': false});
    expect(await service.isEnabled('test_experiment'), isFalse);
  });

  test('is off when the switch document is missing', () async {
    final firestore = FakeFirebaseFirestore();
    final service = ExperimentService(firestore: firestore);

    expect(await service.isEnabled('test_experiment'), isFalse);
  });

  test('is off when the enabled field is not strictly true', () async {
    final firestore = FakeFirebaseFirestore();
    final service = ExperimentService(firestore: firestore);
    await firestore.collection('experiments').doc('test_experiment').set({
      'enabled': 'true',
    });

    expect(await service.isEnabled('test_experiment'), isFalse);
  });

  test('is off when the switch cannot be read', () async {
    final service = ExperimentService(firestore: _ThrowingFirestore());

    expect(await service.isEnabled('test_experiment'), isFalse);
  });

  test('is off when reading the switch times out', () async {
    final firestore = _MockFirebaseFirestore();
    final experiments = _MockCollectionReference();
    final doc = _MockDocumentReference();

    when(() => firestore.collection('experiments')).thenReturn(experiments);
    when(() => experiments.doc('test_experiment')).thenReturn(doc);
    when(() => doc.get()).thenAnswer(
      (_) => Completer<DocumentSnapshot<Map<String, dynamic>>>().future,
    );

    final service = ExperimentService(
      firestore: firestore,
      timeout: const Duration(milliseconds: 10),
    );

    expect(await service.isEnabled('test_experiment'), isFalse);
  });
}
