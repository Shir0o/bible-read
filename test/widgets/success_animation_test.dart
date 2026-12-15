import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/widgets/success_animation.dart';
import 'package:bible_read/services/vibration_service.dart';

class _RecordingVibrationService extends VibrationService {
  int mediumCount = 0;

  @override
  Future<void> mediumImpact() async {
    mediumCount++;
  }
}

void main() {
  testWidgets('renders animation and dismisses on tap', (tester) async {
    var dismissed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SuccessAnimation(onDismiss: () => dismissed = true),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byType(SuccessAnimation));
    expect(dismissed, isTrue);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('invokes vibration when shown', (tester) async {
    final service = _RecordingVibrationService();
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    SuccessAnimation.show(
      tester.element(find.byType(Scaffold)),
      vibrationService: service,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(service.mediumCount, 1);
  });
}
