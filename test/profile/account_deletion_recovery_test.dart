import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/services/account_deletion_service.dart';
import 'package:ilarclinic/features/profile/ui/delete_account_screen.dart';
import 'package:ilarclinic/features/profile/ui/recover_account_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AccountDeletionService 30-Day Lifecycle Tests', () {
    test('buildScheduledDeletionFields sets pending_deletion and +30 days',
        () {
      final now = DateTime(2026, 12, 1, 10, 0);
      final fields =
          AccountDeletionService.buildScheduledDeletionFields(now: now);

      expect(fields['accountStatus'], 'pending_deletion');
      expect(
        DateTime.parse(fields['scheduledDeletionAt'] as String),
        DateTime(2026, 12, 31, 10, 0),
      );
    });

    test(
        'evaluateProfile returns pendingRecovery within 30 days and expiredReadyToPurge after 30 days',
        () {
      final requestedAt = DateTime(2026, 12, 1, 10, 0);
      final pendingProfile = {
        'fullName': 'Test Patient',
        ...AccountDeletionService.buildScheduledDeletionFields(now: requestedAt),
      };

      // Day 5 -> 25 days remaining -> recoverable
      final day5 = AccountDeletionService.evaluateProfile(
        pendingProfile,
        now: DateTime(2026, 12, 6, 10, 0),
      );
      expect(day5.isPendingRecovery, isTrue);
      expect(day5.daysRemaining, 25);

      // Day 31 -> expired -> ready for permanent purge
      final day31 = AccountDeletionService.evaluateProfile(
        pendingProfile,
        now: DateTime(2027, 1, 1, 10, 0),
      );
      expect(day31.isExpiredReadyToPurge, isTrue);
      expect(day31.daysRemaining, 0);

      // Active / restored profile
      final restored = AccountDeletionService.evaluateProfile({
        'fullName': 'Test Patient',
        ...AccountDeletionService.buildRestoredFields(),
      });
      expect(restored.isActive, isTrue);
    });
  });

  group('DeleteAccountScreen & RecoverAccountScreen Widget Tests', () {
    testWidgets(
        'DeleteAccountScreen shows 30-day recovery window copy without legacy diagnostic files text',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: DeleteAccountScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Schedule Account Deletion (30 Days)'),
        findsNWidgets(2),
      );
      expect(find.textContaining('30-day recovery window'), findsOneWidget);
      expect(find.textContaining('Uploaded diagnostic files'), findsNothing);
    });

    testWidgets(
        'RecoverAccountScreen shows countdown, Keep & Restore Account, and Continue Deletion',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: RecoverAccountScreen(
              args: RecoverAccountArgs(
                phone: '+919898989898',
                uid: 'u1',
                scheduledDeletionAt: DateTime(2026, 12, 31),
                daysRemaining: 25,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Your Account Is Scheduled for Deletion'),
        findsOneWidget,
      );
      expect(
        find.text('25 days remaining · Scheduled 31 Dec 2026'),
        findsOneWidget,
      );
      expect(find.text('Keep & Restore Account'), findsOneWidget);
      expect(find.text('Continue Deletion & Log Out'), findsOneWidget);
    });
  });
}
