import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/models/user_preferences.dart';

void main() {
  test('usage measurement defaults on when the preference is missing', () {
    expect(const UserPreferences().usageMeasurementEnabled, isTrue);
    expect(UserPreferences.fromFirestore(null).usageMeasurementEnabled, isTrue);
    expect(
      UserPreferences.fromFirestore(const {}).usageMeasurementEnabled,
      isTrue,
    );
  });

  test('parses and serializes the usage measurement opt-out', () {
    final prefs = UserPreferences.fromFirestore(
      const {'usageMeasurementEnabled': false},
    );
    expect(prefs.usageMeasurementEnabled, isFalse);
    expect(prefs.toFirestore()['usageMeasurementEnabled'], isFalse);

    final updated = prefs.copyWith(usageMeasurementEnabled: true);
    expect(updated.usageMeasurementEnabled, isTrue);
  });
}
