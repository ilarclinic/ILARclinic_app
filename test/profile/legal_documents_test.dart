import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/localization/app_localizations.dart';
import 'package:ilarclinic/core/providers/session_provider.dart';
import 'package:ilarclinic/core/routing/app_router.dart';
import 'package:ilarclinic/features/profile/ui/legal_documents_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LegalDocumentsScreen & Play Store Compliance Tests', () {
    testWidgets(
        'Renders Privacy Policy, Data Usage, and Terms tabs with Firebase & Zero-AI commitments',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            initialSessionProvider.overrideWithValue(const SessionState()),
          ],
          child: const MaterialApp(
            home: LegalDocumentsScreen(initialTab: 0),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Legal, Privacy & Data Usage'), findsOneWidget);
      expect(find.text('Privacy Policy'), findsOneWidget);
      expect(find.text('Data Usage'), findsOneWidget);
      expect(find.text('Terms'), findsOneWidget);

      expect(
        find.text('Firebase Security & Zero-AI Guarantee'),
        findsOneWidget,
      );
      expect(
        find.textContaining('NEVER used for AI/ML training'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('3. Strict Doctor-Only Access & Zero AI Training'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.text('3. Strict Doctor-Only Access & Zero AI Training'),
        findsOneWidget,
      );

      // Switch to Data Usage tab
      await tester.tap(find.text('Data Usage'));
      await tester.pumpAndSettle();

      expect(find.text('Where Your Data Is Stored'), findsOneWidget);
      expect(find.text('Who Can Access Clinical Data'), findsOneWidget);
      expect(find.text('Zero AI Training & Zero Ads'), findsOneWidget);

      // Switch to Terms tab
      await tester.tap(find.text('Terms'));
      await tester.pumpAndSettle();

      expect(find.text('1. Medical Emergency Disclaimer'), findsOneWidget);
      expect(find.text('2. Eligibility & Guardian Consent'), findsOneWidget);
    });

    testWidgets(
        'Unauthenticated users can open /legal/terms, /legal/privacy, and /legal/data-usage',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            initialSessionProvider.overrideWithValue(const SessionState()),
          ],
          child: MaterialApp.router(
            routerConfig: appRouter,
          ),
        ),
      );
      await tester.pumpAndSettle();

      appRouter.go('/legal/terms');
      await tester.pumpAndSettle();
      expect(find.text('1. Medical Emergency Disclaimer'), findsOneWidget);

      appRouter.go('/legal/data-usage');
      await tester.pumpAndSettle();
      expect(find.text('Zero AI Training & Zero Ads'), findsOneWidget);

      appRouter.go('/legal/privacy');
      await tester.pumpAndSettle();
      expect(
        find.text('Firebase Security & Zero-AI Guarantee'),
        findsOneWidget,
      );
    });

    test('All 6 languages provide Privacy Policy, Data Usage, and Terms labels',
        () {
      for (final code in ['en', 'ta', 'hi', 'te', 'ml', 'kn']) {
        final l10n = AppLocalizations(code);
        expect(l10n.privacyPolicy, isNotEmpty);
        expect(l10n.dataUsage, isNotEmpty);
        expect(l10n.termsAndConditions, isNotEmpty);
      }
    });
  });
}
