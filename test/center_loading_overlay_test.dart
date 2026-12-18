import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/shared/widgets/center_loading_overlay.dart';

void main() {
  testWidgets(
      'CenterLoadingOverlay.run shows centered loader while pending and closes when complete',
      (tester) async {
    final completer = Completer<String>();
    String? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await CenterLoadingOverlay.run(
                    context,
                    () => completer.future,
                    message: 'Saving bill...',
                  );
                },
                child: const Text('Go'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Go'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Saving bill...'), findsOneWidget);

    completer.complete('done');
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Saving bill...'), findsNothing);
    expect(result, 'done');
  });
}
