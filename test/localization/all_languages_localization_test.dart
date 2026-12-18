import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/localization/app_localizations.dart';
import 'package:ilarclinic/core/providers/language_provider.dart';
import 'package:ilarclinic/core/services/rx_localization_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('All 6 Languages UI Localization Tests', () {
    test('Tamil, Hindi, Telugu, Malayalam, and Kannada all translate UI strings away from English', () {
      const en = AppLocalizations('en');
      final nonEnglishCodes = ['ta', 'hi', 'te', 'ml', 'kn'];

      for (final code in nonEnglishCodes) {
        final loc = AppLocalizations(code);
        expect(loc.navHome, isNot(en.navHome), reason: '$code navHome');
        expect(
          loc.navAppointments,
          isNot(en.navAppointments),
          reason: '$code navAppointments',
        );
        expect(loc.navRecords, isNot(en.navRecords), reason: '$code navRecords');
        expect(loc.navProfile, isNot(en.navProfile), reason: '$code navProfile');
        expect(
          loc.greetingMorning,
          isNot(en.greetingMorning),
          reason: '$code greetingMorning',
        );
        expect(
          loc.bookAppointmentCta,
          isNot(en.bookAppointmentCta),
          reason: '$code bookAppointmentCta',
        );
        expect(
          loc.ourDoctors,
          isNot(en.ourDoctors),
          reason: '$code ourDoctors',
        );
        expect(
          loc.statusConfirmed,
          isNot(en.statusConfirmed),
          reason: '$code statusConfirmed',
        );
        expect(
          loc.prescriptionsTab,
          isNot(en.prescriptionsTab),
          reason: '$code prescriptionsTab',
        );
        expect(
          loc.preferredLanguage,
          isNot(en.preferredLanguage),
          reason: '$code preferredLanguage',
        );
        expect(loc.logout, isNot(en.logout), reason: '$code logout');
      }
    });

    test('LanguageNotifier updates appLocalizationsProvider reactively and persists selection', () async {
      final container1 = ProviderContainer();
      container1.read(languageProvider.notifier).setLanguageByCode('kn');

      expect(container1.read(languageProvider).code, 'kn');
      expect(container1.read(appLocalizationsProvider).navHome, 'ಮುಖಪುಟ');
      expect(container1.read(appLocalizationsProvider).logout, 'ಲಾಗ್ ಔಟ್');

      await Future<void>.delayed(const Duration(milliseconds: 50));
      container1.dispose();

      // Simulate cold restart
      final loaded = await LanguageNotifier.loadSavedLanguage();
      expect(loaded.code, 'kn');

      final container2 = ProviderContainer(
        overrides: [initialLanguageProvider.overrideWithValue(loaded)],
      );
      addTearDown(container2.dispose);
      expect(container2.read(languageProvider).code, 'kn');
      expect(container2.read(appLocalizationsProvider).navProfile, 'ಪ್ರೊಫೈಲ್');
    });
  });

  group('RxLocalizationService Kannada (kn) Tests', () {
    test('Translates headers, vitals, forms, meal timings, and advice into Kannada while preserving numeric frequency', () {
      expect(
        RxLocalizationService.translateClinicTagline('kn'),
        contains('ಮಹಿಳಾ ಮತ್ತು ಮೂಳೆ'),
      );
      expect(
        RxLocalizationService.translateVitalLabel('BP', 'kn'),
        contains('ರಕ್ತದೊತ್ತಡ'),
      );
      expect(
        RxLocalizationService.translateTableHeader('Medicine', 'kn'),
        'ಔಷಧಿಯ ಹೆಸರು',
      );
      expect(
        RxLocalizationService.translateForm('Tablet', 'kn'),
        'ಮಾತ್ರೆ (Tab.)',
      );
      expect(
        RxLocalizationService.translateTiming('After food', 'kn'),
        contains('ಊಟದ ನಂತರ'),
      );
      expect(
        RxLocalizationService.translateAdvice('Avoid climbing stairs', 'kn'),
        contains('ಮೆಟ್ಟಿಲುಗಳನ್ನು ಹತ್ತುವುದನ್ನು'),
      );
      expect(
        RxLocalizationService.translateFollowUp('Review after 7 days', 'kn'),
        contains('7 ದಿನಗಳ ನಂತರ'),
      );
      // Numeric frequency strictly untouched
      expect(RxLocalizationService.translateFrequency('1-0-1', 'kn'), '1-0-1');
    });
  });
}
