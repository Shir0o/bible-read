import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bible_read/services/app_check_service.dart';
import 'package:bible_read/services/nudge_service.dart';
import 'package:bible_read/widgets/nudge_sheet.dart';

Widget _host({required Future<NudgeResult> Function(String) onSend}) {
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: FilledButton(
            onPressed: () => showNudgeSheet(
              context,
              person: const NudgePerson(name: 'Mona Lisa'),
              onSend: onSend,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('sends a preset note and shows confirmation', (tester) async {
    String? captured;
    await tester.pumpWidget(
      _host(
        onSend: (m) async {
          captured = m;
          return NudgeResult.sent;
        },
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Nudge Mona'), findsOneWidget);
    expect(find.text(kNudgePresets.first), findsOneWidget);

    await tester.tap(find.text('Send nudge'));
    await tester.pumpAndSettle();

    expect(captured, kNudgePresets.first);
    expect(find.text('Nudge sent to Mona'), findsOneWidget);
  });

  testWidgets('selecting another preset sends that preset note', (
    tester,
  ) async {
    String? captured;
    await tester.pumpWidget(
      _host(
        onSend: (m) async {
          captured = m;
          return NudgeResult.sent;
        },
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text(kNudgePresets[1]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Send nudge'));
    await tester.pumpAndSettle();

    expect(captured, kNudgePresets[1]);
    expect(find.text('Nudge sent to Mona'), findsOneWidget);
  });

  testWidgets('alreadySent surfaces gentle copy without confirmation', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        onSend: (m) async {
          return NudgeResult.alreadySent;
        },
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Send nudge'));
    await tester.pumpAndSettle();

    expect(find.textContaining('already nudged Mona'), findsOneWidget);
    expect(find.text('Nudge sent to Mona'), findsNothing);
  });

  testWidgets('a refused app check says so and can be sent again', (
    tester,
  ) async {
    var sends = 0;
    await tester.pumpWidget(
      _host(
        onSend: (m) async {
          sends++;
          if (sends == 1) throw const AppCheckRefusedException();
          return NudgeResult.sent;
        },
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send nudge'));
    await tester.pumpAndSettle();

    expect(find.textContaining('couldn’t be verified'), findsOneWidget);

    await tester.tap(find.text('Send nudge'));
    await tester.pumpAndSettle();

    expect(find.text('Nudge sent to Mona'), findsOneWidget);
  });
}
