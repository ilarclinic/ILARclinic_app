import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/providers/language_provider.dart';
import 'package:ilarclinic/core/services/rx_localization_service.dart';
import 'package:ilarclinic/doctor/data/models/prescription_rx.dart';

void main() {
  group('Rx Localization Engine Tests (Tamil & Multi-Language)', () {
    test('Tamil header and clinic tagline translations', () {
      final banner = RxLocalizationService.translateTimingBanner('ta');
      expect(banner, contains('நேரம்'));
      expect(banner, contains('10.00 am - 1.00 pm')); // Numbers preserved

      final tagline = RxLocalizationService.translateClinicTagline('ta');
      expect(tagline, contains('முழுமையான பெண்கள் மற்றும் எலும்பியல்'));

      final prefix = RxLocalizationService.translateAppointmentPrefix('ta');
      expect(prefix, contains('முன்பதிவு மூலம்'));
    });

    test('Demographics, Gender and Age with number preservation', () {
      expect(RxLocalizationService.translateGender('Male', 'ta'), 'ஆண்');
      expect(RxLocalizationService.translateGender('Female', 'ta'), 'பெண்');
      expect(RxLocalizationService.translateGender('Other', 'ta'), 'மற்றவை');

      // English
      expect(RxLocalizationService.translateGender('Male', 'en'), 'Male');

      // Age: numbers preserved with Tamil label
      expect(RxLocalizationService.translateAge('45 yrs', 'ta'), '45 வயது');
      expect(RxLocalizationService.translateAge('12', 'ta'), '12 வயது');
      expect(RxLocalizationService.translateAdultOrChild(true, 'ta'), 'பெரியவர்');
      expect(RxLocalizationService.translateAdultOrChild(false, 'ta'), 'குழந்தை');
    });

    test('Vitals labels translation with measurement unit preservation', () {
      expect(RxLocalizationService.translateVitalLabel('BP', 'ta'),
          'இரத்த அழுத்தம் (BP)');
      expect(RxLocalizationService.translateVitalLabel('Pulse', 'ta'),
          'நாடித் துடிப்பு (Pulse)');
      expect(RxLocalizationService.translateVitalLabel('SpO2', 'ta'),
          'ஆக்சிஜன் (SpO2)');
      expect(RxLocalizationService.translateVitalLabel('Temp', 'ta'),
          'உடல் வெப்பநிலை (Temp)');
      expect(RxLocalizationService.translateVitalLabel('Wt', 'ta'),
          'உடல் எடை (Wt)');
    });

    test('Medication table headers translation', () {
      expect(RxLocalizationService.translateTableHeader('Medicine', 'ta'),
          'மருந்து பெயர்');
      expect(RxLocalizationService.translateTableHeader('Dose', 'ta'),
          'அளவு / முறை');
      expect(RxLocalizationService.translateTableHeader('Timing', 'ta'),
          'உட்கொள்ளும் நேரம்');
      expect(RxLocalizationService.translateTableHeader('Days', 'ta'),
          'நாட்கள்');
    });

    test('Dosage forms translation with safety acronym retention', () {
      expect(RxLocalizationService.translateForm('Tab.', 'ta'),
          'மாத்திரை (Tab.)');
      expect(RxLocalizationService.translateForm('Cap.', 'ta'),
          'கேப்சூல் (Cap.)');
      expect(RxLocalizationService.translateForm('Syp.', 'ta'),
          'சிரப் (Syp.)');
      expect(RxLocalizationService.translateForm('Inj.', 'ta'),
          'ஊசி (Inj.)');
      expect(RxLocalizationService.translateForm('Oint.', 'ta'),
          'களிம்பு (Oint.)');
      expect(RxLocalizationService.translateForm('Gel', 'ta'),
          'ஜெல் (Gel)');
    });

    test('CRITICAL RULE: Numeric frequency patterns remain 100% UNTOUCHED', () {
      // 1-0-1, 1-0-0, 0-1-0, 1-1-1 must stay in numeric form
      expect(RxLocalizationService.translateFrequency('1-0-1', 'ta'), '1-0-1');
      expect(RxLocalizationService.translateFrequency('1-0-0', 'ta'), '1-0-0');
      expect(RxLocalizationService.translateFrequency('0-1-0', 'ta'), '0-1-0');
      expect(RxLocalizationService.translateFrequency('0-0-1', 'ta'), '0-0-1');
      expect(RxLocalizationService.translateFrequency('1-1-1', 'ta'), '1-1-1');
    });

    test('Text frequency descriptions translate to clear localized instructions', () {
      expect(RxLocalizationService.translateFrequency('Once daily', 'ta'),
          contains('ஒரு வேளை'));
      expect(RxLocalizationService.translateFrequency('Twice daily', 'ta'),
          contains('இரு வேளை'));
      expect(RxLocalizationService.translateFrequency('Thrice daily', 'ta'),
          contains('மூன்று வேளை'));
      expect(RxLocalizationService.translateFrequency('SOS', 'ta'),
          contains('தேவைப்படும் போது'));
    });

    test('Meal directions and timings translate accurately', () {
      expect(RxLocalizationService.translateTiming('After food', 'ta'),
          'உணவுக்கு பின் (After food)');
      expect(RxLocalizationService.translateTiming('Before food', 'ta'),
          'உணவுக்கு முன் (Before food)');
      expect(RxLocalizationService.translateTiming('Empty stomach', 'ta'),
          'வெறும் வயிற்றில் (Empty stomach)');
      expect(RxLocalizationService.translateTiming('At bedtime', 'ta'),
          'படுக்கைக்கு முன் (At bedtime)');
    });

    test('Clinical advice and lifestyle translations', () {
      final stairs = RxLocalizationService.translateAdvice(
          'Avoid climbing stairs', 'ta');
      expect(stairs, contains('படிக்கட்டுகளில் ஏறுவதை தவிர்க்கவும்'));

      final crossLeg = RxLocalizationService.translateAdvice(
          'Avoid sitting cross-legged', 'ta');
      expect(crossLeg, contains('சம்மணம் இட்டு அமர்வதை தவிர்க்கவும்'));

      final water = RxLocalizationService.translateAdvice(
          'Drink plenty of water', 'ta');
      expect(water, contains('அதிக அளவு தண்ணீர் அருந்தவும்'));
    });

    test('Follow-up review date translation', () {
      final fuDate = RxLocalizationService.translateFollowUp('2026-11-25', 'ta');
      expect(fuDate, 'அடுத்த மறுபரிசோதனை தேதி: 2026-11-25');

      final fuDays = RxLocalizationService.translateFollowUp('Review after 5 days', 'ta');
      expect(fuDays, 'அடுத்த மறுபரிசோதனை: 5 நாட்களுக்குப் பிறகு');
    });

    test('CRITICAL RULE: Medicine brand name and strength remain untouched in prescription model', () {
      const med = PrescribedMedicineRx(
        brandName: 'Dolo',
        genericComposition: 'Paracetamol',
        strength: '650mg',
        form: 'Tab.',
        frequency: '1-0-1',
        timing: 'After food',
        duration: '5 days',
      );

      // Verify that medicine brandName and strength remain untouched English/Latin
      expect(med.brandName, 'Dolo');
      expect(med.strength, '650mg');

      final localizedForm = RxLocalizationService.translateForm(med.form, 'ta');
      final localizedFreq = RxLocalizationService.translateFrequency(med.frequency, 'ta');
      final localizedTiming = RxLocalizationService.translateTiming(med.timing, 'ta');
      final localizedDuration = med.duration.replaceAll(RegExp(r'[^0-9]'), '');

      expect(localizedForm, 'மாத்திரை (Tab.)');
      expect(localizedFreq, '1-0-1'); // Numeric untouched
      expect(localizedTiming, 'உணவுக்கு பின் (After food)');
      expect(localizedDuration, '5'); // Digits untouched
    });

    test('Hindi (hi) translations test', () {
      final banner = RxLocalizationService.translateTimingBanner('hi');
      expect(banner, contains('समय'));
      expect(banner, contains('10.00 am - 1.00 pm'));

      expect(RxLocalizationService.translateGender('Male', 'hi'), 'पुरुष');
      expect(RxLocalizationService.translateAge('30 yrs', 'hi'), '30 वर्ष');
      expect(RxLocalizationService.translateVitalLabel('BP', 'hi'), 'रक्तचाप (BP)');
      expect(RxLocalizationService.translateTableHeader('Medicine', 'hi'), 'दवा का नाम');
      expect(RxLocalizationService.translateForm('Tab.', 'hi'), 'गोली (Tab.)');
      expect(RxLocalizationService.translateFrequency('1-0-1', 'hi'), '1-0-1'); // Numeric intact
      expect(RxLocalizationService.translateTiming('After food', 'hi'), 'भोजन के बाद (After food)');
      expect(RxLocalizationService.translateFollowUp('2026-11-25', 'hi'), 'अगली समीक्षा तिथि: 2026-11-25');
      expect(RxLocalizationService.translateDigitallySigned('hi'), contains('डिजिटल'));
    });

    test('Malayalam (ml) translations test', () {
      final banner = RxLocalizationService.translateTimingBanner('ml');
      expect(banner, contains('സമയം'));
      expect(banner, contains('10.00 am - 1.00 pm'));

      expect(RxLocalizationService.translateGender('Male', 'ml'), 'പുരുഷൻ');
      expect(RxLocalizationService.translateAge('28 yrs', 'ml'), '28 വയസ്സ്');
      expect(RxLocalizationService.translateVitalLabel('BP', 'ml'), 'രക്തസമ്മർദ്ദം (BP)');
      expect(RxLocalizationService.translateTableHeader('Medicine', 'ml'), 'മരുന്നിന്റെ പേര്');
      expect(RxLocalizationService.translateForm('Tab.', 'ml'), 'ഗുളിക (Tab.)');
      expect(RxLocalizationService.translateFrequency('1-0-1', 'ml'), '1-0-1'); // Numeric intact
      expect(RxLocalizationService.translateTiming('After food', 'ml'), 'ഭക്ഷണത്തിന് ശേഷം (After food)');
      expect(RxLocalizationService.translateFollowUp('2026-11-25', 'ml'), 'അടുത്ത പരിശോധന തീയതി: 2026-11-25');
      expect(RxLocalizationService.translateDigitallySigned('ml'), contains('ഡിജിറ്റലായി'));
    });

    test('Telugu (te) translations test', () {
      final banner = RxLocalizationService.translateTimingBanner('te');
      expect(banner, contains('సమయం'));
      expect(banner, contains('10.00 am - 1.00 pm'));

      expect(RxLocalizationService.translateGender('Male', 'te'), 'పురుషుడు');
      expect(RxLocalizationService.translateAge('40 yrs', 'te'), '40 సం.');
      expect(RxLocalizationService.translateVitalLabel('BP', 'te'), 'రక్తపోటు (BP)');
      expect(RxLocalizationService.translateTableHeader('Medicine', 'te'), 'మందు పేరు');
      expect(RxLocalizationService.translateForm('Tab.', 'te'), 'మాత్ర (Tab.)');
      expect(RxLocalizationService.translateFrequency('1-0-1', 'te'), '1-0-1'); // Numeric intact
      expect(RxLocalizationService.translateTiming('After food', 'te'), 'భోజనం తర్వాత (After food)');
      expect(RxLocalizationService.translateFollowUp('2026-11-25', 'te'), 'తదుపరి సమీక్ష తేదీ: 2026-11-25');
      expect(RxLocalizationService.translateDigitallySigned('te'), contains('డిజిటల్'));
    });
  });

  group('Language Notifier & Preferences Tests', () {
    test('LanguageNotifier switches language by code and display name', () {
      final notifier = LanguageNotifier();
      expect(notifier.state.code, 'en');

      notifier.setLanguageByCode('ta');
      expect(notifier.state.code, 'ta');
      expect(notifier.state.name, 'Tamil');
      expect(notifier.state.nativeName, 'தமிழ்');

      notifier.setLanguageByCode('hi');
      expect(notifier.state.code, 'hi');
      expect(notifier.state.name, 'Hindi');

      notifier.setLanguageByCode('ml');
      expect(notifier.state.code, 'ml');
      expect(notifier.state.name, 'Malayalam');

      notifier.setLanguageByCode('te');
      expect(notifier.state.code, 'te');
      expect(notifier.state.name, 'Telugu');

      notifier.setLanguageByCode('en');
      expect(notifier.state.code, 'en');
    });
  });
}
