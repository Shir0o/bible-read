import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/experiment.dart';
import 'error_logger.dart';

/// Reads remote experiment switches from `experiments/{experimentId}`.
///
/// Off unless the switch document exists with `enabled: true`. A missing or
/// unreadable switch, including an offline or timed-out read, falls back to
/// off instead of throwing. Client writes are denied by Firestore rules, so
/// switches are toggled only through the Firebase console or Admin SDK.
class ExperimentService {
  ExperimentService({
    FirebaseFirestore? firestore,
    this.timeout = const Duration(seconds: 2),
  }) : firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore firestore;
  final Duration timeout;

  /// Fetches the switch for [experimentId]. Never throws; failures resolve to
  /// an off switch.
  Future<Experiment> fetch(String experimentId) async {
    try {
      final doc = await firestore
          .collection('experiments')
          .doc(experimentId)
          .get()
          .timeout(timeout);
      return Experiment.fromFirestore(experimentId, doc.data());
    } catch (e, st) {
      await ErrorLogger.log(e, st);
      return Experiment(id: experimentId);
    }
  }

  /// Whether [experimentId] is on. Off when missing, unreadable, or offline.
  Future<bool> isEnabled(String experimentId) async =>
      (await fetch(experimentId)).enabled;
}
