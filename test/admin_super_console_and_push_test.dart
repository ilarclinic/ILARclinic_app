import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ilarclinic/core/models/clinic_info_config.dart';
import 'package:ilarclinic/core/providers/clinic_live_config_provider.dart';
import 'package:ilarclinic/core/services/fcm_push_relay_service.dart';
import 'package:ilarclinic/features/admin/services/admin_operations_service.dart';
import 'package:ilarclinic/features/profile/ui/help_support_screen.dart';
import 'package:ilarclinic/features/profile/ui/legal_documents_screen.dart';

void main() {
  tearDown(() {
    FcmPushRelayService.resetTestConfig();
  });

  group('ClinicInfoConfig & LegalDocumentsConfig Tests', () {
    test('ClinicInfoConfig serializes and falls back safely on empty fields', () {
      const cfg = ClinicInfoConfig(
        clinicEmail: 'support@ilarclinic.com',
        whatsappPhone: '+91 90000 11111',
        receptionPhone: '+91 90000 22222',
      );
      final parsed = ClinicInfoConfig.fromJson(cfg.toJson());
      expect(parsed.clinicEmail, 'support@ilarclinic.com');
      expect(parsed.whatsappPhone, '+91 90000 11111');
      expect(parsed.receptionPhone, '+91 90000 22222');

      final emptyParsed = ClinicInfoConfig.fromJson(const {});
      expect(emptyParsed.clinicEmail, 'contact@ilarclinic.com');
      expect(emptyParsed.receptionPhone, '+91 95660 24185');
      expect(emptyParsed.altReceptionPhone, '');
    });

    test('LegalDocumentsConfig preserves existing default sections non-destructively', () {
      final parsed = LegalDocumentsConfig.fromJson(const {});
      expect(parsed.privacySections.length, 6);
      expect(parsed.dataUsageSections.length, 5);
      expect(parsed.termsSections.length, 5);
      expect(parsed.guaranteeTitle, contains('Zero-AI'));
    });

    test('AdminOperationsService.phonesMatch handles +91 vs 10-digit formats', () {
      expect(
        AdminOperationsService.phonesMatch('+91 98989 89898', '9898989898'),
        isTrue,
      );
      expect(
        AdminOperationsService.phonesMatch('9898989898', '919898989898'),
        isTrue,
      );
      expect(
        AdminOperationsService.phonesMatch('9898989898', '9999999999'),
        isFalse,
      );
    });
  });

  group('FcmPushRelayService Killed-App Push Tests', () {
    test('matchesTokenRecipient isolates roles and supports patient broadcasts', () {
      // Targeted patient notification
      expect(
        FcmPushRelayService.matchesTokenRecipient(
          tokenRole: 'patient',
          tokenRecipientId: '+919898989898',
          targetRole: 'patient',
          targetRecipientId: '9898989898',
        ),
        isTrue,
      );
      // Wrong patient phone
      expect(
        FcmPushRelayService.matchesTokenRecipient(
          tokenRole: 'patient',
          tokenRecipientId: '9111111111',
          targetRole: 'patient',
          targetRecipientId: '9898989898',
        ),
        isFalse,
      );
      // Broadcast to all patients (e.g. Doctor Unavailable)
      expect(
        FcmPushRelayService.matchesTokenRecipient(
          tokenRole: 'patient',
          tokenRecipientId: '9111111111',
          targetRole: 'patient',
          targetRecipientId: 'all',
        ),
        isTrue,
      );
      // Doctor isolation
      expect(
        FcmPushRelayService.matchesTokenRecipient(
          tokenRole: 'patient',
          tokenRecipientId: '9898989898',
          targetRole: 'doctor',
          targetRecipientId: 'ramprasath',
        ),
        isFalse,
      );
    });

    test('postToPushWorker sends expected payload to Worker /push/send', () async {
      Map<String, dynamic>? sentBody;
      FcmPushRelayService.configureForTest(
        client: MockClient((req) async {
          sentBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'sent': 1,
              'failed': 0,
              'unregisteredTokens': [],
            }),
            200,
          );
        }),
      );

      final ok = await FcmPushRelayService.postToPushWorker(
        tokens: const ['fcm_tok_123'],
        title: 'Appointment Confirmed!',
        body: 'Your visit is confirmed.',
        data: const {'actionRoute': '/appointments/1'},
      );

      expect(ok, isTrue);
      expect(sentBody?['tokens'], ['fcm_tok_123']);
      expect(sentBody?['title'], 'Appointment Confirmed!');
      expect((sentBody?['data'] as Map)['actionRoute'], '/appointments/1');
    });
  });

  group('Live Admin-Synced Patient Screens Widget Tests', () {
    testWidgets('HelpSupportScreen reflects live ClinicInfoConfig updates',
        (tester) async {
      const liveInfo = ClinicInfoConfig(
        clinicEmail: 'desk@ilarclinic.com',
        whatsappPhone: '+91 90000 33333',
        receptionPhone: '+91 90000 44444',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clinicInfoStreamProvider
                .overrideWith((ref) => Stream.value(liveInfo)),
          ],
          child: const MaterialApp(home: HelpSupportScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('desk@ilarclinic.com'), findsOneWidget);
      expect(find.text('+91 90000 33333'), findsOneWidget);
      expect(find.text('+91 90000 44444'), findsOneWidget);
    });

    testWidgets('LegalDocumentsScreen renders live LegalDocumentsConfig',
        (tester) async {
      const customLegal = LegalDocumentsConfig(
        privacySections: [
          LegalSectionItem(
            title: '1. Custom Privacy Section',
            body: 'Live edited privacy body.',
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            legalDocumentsStreamProvider
                .overrideWith((ref) => Stream.value(customLegal)),
            clinicInfoStreamProvider
                .overrideWith((ref) => Stream.value(const ClinicInfoConfig())),
          ],
          child: const MaterialApp(home: LegalDocumentsScreen(initialTab: 0)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1. Custom Privacy Section'), findsOneWidget);
      expect(find.text('Live edited privacy body.'), findsOneWidget);
    });
  });
}
