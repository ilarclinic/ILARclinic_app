import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ilarclinic/features/splash/ui/animated_splash_screen.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  for (final viewport in [
    (name: 'Mobile 360x780', size: const Size(360, 780)),
    (name: 'Desktop 1280x800', size: const Size(1280, 800)),
  ]) {
    testWidgets(
      'AnimatedSplashScreen renders official logo and completes without overflow on ${viewport.name}',
      (tester) async {
        tester.view.physicalSize = viewport.size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var completed = false;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              splashDurationProvider
                  .overrideWithValue(const Duration(milliseconds: 500)),
            ],
            child: MaterialApp(
              home: AnimatedSplashScreen(
                onCompleted: () => completed = true,
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 350));
        expect(find.byType(Image), findsOneWidget);
        expect(find.text('ILAR CLINIC'), findsOneWidget);
        expect(find.text('Holistic Women & Ortho Care'), findsOneWidget);
        expect(completed, isFalse);

        await tester.pumpAndSettle();
        expect(completed, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
