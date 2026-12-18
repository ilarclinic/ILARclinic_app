import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/language_provider.dart';

/// Centralized dynamic localization dictionary for the ILAR Clinic patient portal.
/// Supports English ('en'), Tamil ('ta'), Hindi ('hi'), Telugu ('te'),
/// Malayalam ('ml'), and Kannada ('kn').
class AppLocalizations {
  final String languageCode;

  const AppLocalizations(this.languageCode);

  bool get isTamil => languageCode == 'ta';
  bool get isHindi => languageCode == 'hi';
  bool get isTelugu => languageCode == 'te';
  bool get isMalayalam => languageCode == 'ml';
  bool get isKannada => languageCode == 'kn';

  String _t({
    required String en,
    required String ta,
    required String hi,
    required String te,
    required String ml,
    required String kn,
  }) {
    switch (languageCode.toLowerCase()) {
      case 'ta':
        return ta;
      case 'hi':
        return hi;
      case 'te':
        return te;
      case 'ml':
        return ml;
      case 'kn':
        return kn;
      default:
        return en;
    }
  }

  // ── 1. Navigation Shell ───────────────────────────────────────────────────
  String get navHome => _t(
    en: 'Home',
    ta: 'முகப்பு',
    hi: 'होम',
    te: 'హోమ్',
    ml: 'ഹോം',
    kn: 'ಮುಖಪುಟ',
  );

  String get navAppointments => _t(
    en: 'Appointments',
    ta: 'முன்பதிவுகள்',
    hi: 'अपॉइंटमेंट्स',
    te: 'అపాయింట్‌మెంట్లు',
    ml: 'അപ്പോയിന്റ്മെന്റുകൾ',
    kn: 'ನೇಮಕಾತಿಗಳು',
  );

  String get navRecords => _t(
    en: 'Records',
    ta: 'ஆவணங்கள்',
    hi: 'रिकॉर्ड्स',
    te: 'రికార్డులు',
    ml: 'രേഖകൾ',
    kn: 'ದಾಖಲೆಗಳು',
  );

  String get navProfile => _t(
    en: 'Profile',
    ta: 'சுயவிவரம்',
    hi: 'प्रोफ़ाइल',
    te: 'ప్రొఫైల్',
    ml: 'പ്രൊഫൈൽ',
    kn: 'ಪ್ರೊಫೈಲ್',
  );

  // ── 2. Home Screen ────────────────────────────────────────────────────────
  String get greetingMorning => _t(
    en: 'Good Morning',
    ta: 'காலை வணக்கம்',
    hi: 'सुप्रभात',
    te: 'శుభోదయం',
    ml: 'സുപ്രഭാതം',
    kn: 'ಶುಭೋದಯ',
  );

  String get greetingAfternoon => _t(
    en: 'Good Afternoon',
    ta: 'மதிய வணக்கம்',
    hi: 'नमस्कार',
    te: 'శుభ మధ్యాహ్నం',
    ml: 'ശുഭ മധ്യാഹ്നം',
    kn: 'ಶುಭ ಮಧ್ಯಾಹ್ನ',
  );

  String get greetingEvening => _t(
    en: 'Good Evening',
    ta: 'மாலை வணக்கம்',
    hi: 'शुभ संध्या',
    te: 'శుభ సాయంత్రం',
    ml: 'ശുഭ സായാഹ്നം',
    kn: 'ಶುಭ ಸಂಜೆ',
  );

  String get bookAppointmentCta => _t(
    en: 'Book Appointment',
    ta: 'முன்பதிவு செய்ய',
    hi: 'अपॉइंटमेंट बुक करें',
    te: 'అపాయింట్‌మెంట్ బుక్ చేయండి',
    ml: 'അപ്പോയിന്റ്മെന്റ് ബുക്ക് ചെയ്യുക',
    kn: 'ನೇಮಕಾತಿ ಬುಕ್ ಮಾಡಿ',
  );

  String get ourDoctors => _t(
    en: 'Our Doctors',
    ta: 'எங்கள் மருத்துவர்கள்',
    hi: 'हमारे डॉक्टर',
    te: 'మా వైద్యులు',
    ml: 'ഞങ്ങളുടെ ഡോക്ടർമാർ',
    kn: 'ನಮ್ಮ ವೈದ್ಯರು',
  );

  String get clinicServices => _t(
    en: 'Clinic Services',
    ta: 'சிகிச்சை சேவைகள்',
    hi: 'क्लिनिक सेवाएं',
    te: 'క్లినిక్ సేవలు',
    ml: 'ക്ലിനിക് സേവനങ്ങൾ',
    kn: 'ಕ್ಲಿನಿಕ್ ಸೇವೆಗಳು',
  );

  String get upcomingAppointments => _t(
    en: 'Upcoming Appointments',
    ta: 'அடுத்த முன்பதிவுகள்',
    hi: 'आगामी अपॉइंटमेंट्स',
    te: 'రాబోయే అపాయింట్‌మెంట్లు',
    ml: 'വരാനിരിക്കുന്ന അപ്പോയിന്റ്മെന്റുകൾ',
    kn: 'ಮುಂಬರುವ ನೇಮಕಾತಿಗಳು',
  );

  String get pastAppointments => _t(
    en: 'Past Appointments',
    ta: 'கடந்த முன்பதிவுகள்',
    hi: 'पिछले अपॉइंटमेंट्स',
    te: 'గత అపాయింట్‌మెంట్లు',
    ml: 'കഴിഞ്ഞ അപ്പോയിന്റ്മെന്റുകൾ',
    kn: 'ಹಿಂದಿನ ನೇಮಕಾತಿಗಳು',
  );

  String get viewAll => _t(
    en: 'View All',
    ta: 'அனைத்தும்',
    hi: 'सभी देखें',
    te: 'అన్నీ చూడండి',
    ml: 'എല്ലാം കാണുക',
    kn: 'ಎಲ್ಲಾ ನೋಡಿ',
  );

  String get specialistConsultation => _t(
    en: 'Specialist Consultation',
    ta: 'சிறப்பு மருத்துவர் ஆலோசனை',
    hi: 'विशेषज्ञ परामर्श',
    te: 'స్పెషలిస్ట్ కన్సల్టేషన్',
    ml: 'സ്പെഷ്യലിസ്റ്റ് കൺസൾട്ടേഷൻ',
    kn: 'ತಜ್ಞ ವೈದ್ಯರ ಸಲಹೆ',
  );

  String get scheduleVisit => _t(
    en: 'Schedule a Visit',
    ta: 'நேரத்தை தேர்வு செய்க',
    hi: 'विज़िट शेड्यूल करें',
    te: 'సందర్శన షెడ్యూల్ చేయండి',
    ml: 'സന്ദർശനം ഷെഡ്യൂൾ ചെയ്യുക',
    kn: 'ಭೇಟಿಯನ್ನು ನಿಗದಿಪಡಿಸಿ',
  );

  // ── 3. Appointments Screen & Status Chips ────────────────────────────────
  String get statusConfirmed => _t(
    en: 'Confirmed',
    ta: 'உறுதியானது',
    hi: 'पुष्ट',
    te: 'నిర్ధారించబడింది',
    ml: 'സ്ഥിരീകരിച്ചു',
    kn: 'ಖಚಿತವಾಗಿದೆ',
  );

  String get statusPending => _t(
    en: 'Pending',
    ta: 'நிலுவையில்',
    hi: 'लंबित',
    te: 'పెండింగ్‌లో ఉంది',
    ml: 'തീരുമാനമാകാനുള്ളത്',
    kn: 'ಬಾಕಿ ಇದೆ',
  );

  String get statusCancelled => _t(
    en: 'Cancelled',
    ta: 'ரத்து செய்யப்பட்டது',
    hi: 'रद्द किया गया',
    te: 'రద్దు చేయబడింది',
    ml: 'റദ്ദാക്കി',
    kn: 'ರದ್ದುಗೊಂಡಿದೆ',
  );

  String get statusCompleted => _t(
    en: 'Completed',
    ta: 'முடிந்தது',
    hi: 'पूर्ण',
    te: 'పూర్తయింది',
    ml: 'പൂർത്തിയായി',
    kn: 'ಪೂರ್ಣಗೊಂಡಿದೆ',
  );

  String get cancelBooking => _t(
    en: 'Cancel Booking',
    ta: 'ரத்து செய்',
    hi: 'बुकिंग रद्द करें',
    te: 'బుకింగ్ రద్దు చేయండి',
    ml: 'ബുക്കിംഗ് റദ്ദാക്കുക',
    kn: 'ಬುಕಿಂಗ್ ರದ್ದುಮಾಡಿ',
  );

  String get getDirections => _t(
    en: 'Get Directions',
    ta: 'வழித்தடம்',
    hi: 'दिशा-निर्देश प्राप्त करें',
    te: 'దిశలను పొందండి',
    ml: 'വഴി കാണുക',
    kn: 'ಮಾರ್ಗದರ್ಶನ ಪಡೆಯಿರಿ',
  );

  String get addToCalendar => _t(
    en: 'Add to Calendar',
    ta: 'காலண்டர்',
    hi: 'कैलेंडर में जोड़ें',
    te: 'క్యాలెండర్‌లో చేర్చండి',
    ml: 'കലണ്ടറിൽ ചേർക്കുക',
    kn: 'ಕ್ಯಾಲೆಂಡರ್‌ಗೆ ಸೇರಿಸಿ',
  );

  String get followUpDate => _t(
    en: 'Follow-up Date',
    ta: 'மறுபரிசோதனை தேதி',
    hi: 'फॉलो-अप तिथि',
    te: 'ఫాలో-అప్ తేదీ',
    ml: 'തുടർപരിശോധന തീയതി',
    kn: 'ಮರುಪರಿಶೀಲನಾ ದಿನಾಂಕ',
  );

  String get noAppointmentsFound => _t(
    en: 'No appointments found',
    ta: 'முன்பதிவுகள் எதுவும் இல்லை',
    hi: 'कोई अपॉइंटमेंट नहीं मिला',
    te: 'అపాయింట్‌మెంట్లు ఏవీ కనుగొనబడలేదు',
    ml: 'അപ്പോയിന്റ്മെന്റുകളൊന്നും കണ്ടെത്തിയില്ല',
    kn: 'ಯಾವುದೇ ನೇಮಕಾತಿಗಳು ಕಂಡುಬಂದಿಲ್ಲ',
  );

  // ── 4. Prescriptions & Records ────────────────────────────────────────────
  String get records => _t(
    en: 'Prescriptions',
    ta: 'மருந்துச் சீட்டுகள்',
    hi: 'पर्चे',
    te: 'ప్రిస్క్రిప్షన్లు',
    ml: 'കുറിപ്പടികൾ',
    kn: 'ಔಷಧಿ ಚೀಟಿಗಳು',
  );

  String get prescriptionsTab => _t(
    en: 'Prescriptions',
    ta: 'மருந்துச் சீட்டுகள்',
    hi: 'पर्चे',
    te: 'ప్రిస్క్రిప్షన్లు',
    ml: 'കുറിപ്പടികൾ',
    kn: 'ಔಷಧಿ ಚೀಟಿಗಳು',
  );

  String get recordsSubtitle => _t(
    en: 'Digital prescriptions from your doctors',
    ta: 'உங்கள் மருத்துவர்களின் டிஜிட்டல் மருந்துச் சீட்டுகள்',
    hi: 'आपके डॉक्टरों के डिजिटल पर्चे',
    te: 'మీ వైద్యుల డిజిటల్ ప్రిస్క్రిప్షన్లు',
    ml: 'നിങ്ങളുടെ ഡോക്ടർമാരുടെ ഡിജിറ്റൽ കുറിപ്പടികൾ',
    kn: 'ನಿಮ್ಮ ವೈದ್ಯರ ಡಿಜಿಟಲ್ ಔಷಧಿ ಚೀಟಿಗಳು',
  );

  String get prescriptionsAppearHint => _t(
    en: 'Prescriptions from your doctor will appear here.',
    ta: 'உங்கள் மருத்துவர் வழங்கும் மருந்துச் சீட்டுகள் இங்கே தோன்றும்.',
    hi: 'आपके डॉक्टर द्वारा दिए गए पर्चे यहाँ दिखाई देंगे।',
    te: 'మీ వైద్యుడు ఇచ్చిన ప్రిస్క్రిప్షన్లు ఇక్కడ కనిపిస్తాయి.',
    ml: 'നിങ്ങളുടെ ഡോക്ടർ നൽകുന്ന കുറിപ്പടികൾ ഇവിടെ ദൃശ്യമാകും.',
    kn: 'ನಿಮ್ಮ ವೈದ್ಯರು ನೀಡುವ ಔಷಧಿ ಚೀಟಿಗಳು ಇಲ್ಲಿ ಕಾಣಿಸುತ್ತವೆ.',
  );

  String get deleteAction => _t(
    en: 'Delete',
    ta: 'நீக்கு',
    hi: 'हटाएं',
    te: 'తొలగించు',
    ml: 'നീക്കം ചെയ്യുക',
    kn: 'ಅಳಿಸಿ',
  );

  String get shareAsPdf => _t(
    en: 'Share as PDF',
    ta: 'PDF ஆக பகிரவும்',
    hi: 'PDF के रूप में साझा करें',
    te: 'PDF గా షేర్ చేయండి',
    ml: 'PDF ആയി പങ്കിടുക',
    kn: 'PDF ಆಗಿ ಹಂಚಿಕೊಳ್ಳಿ',
  );

  String get generatingPdf => _t(
    en: 'Generating PDF prescription...',
    ta: 'PDF உருவாக்கப்படுகிறது...',
    hi: 'PDF पर्चा तैयार हो रहा है...',
    te: 'PDF ప్రిస్క్రిప్షన్ తయారవుతోంది...',
    ml: 'PDF കുറിപ്പടി തയ്യാറാക്കുന്നു...',
    kn: 'PDF ಔಷಧಿ ಚೀಟಿ ತಯಾರಾಗುತ್ತಿದೆ...',
  );

  String get noPrescriptionsYet => _t(
    en: 'No prescriptions yet',
    ta: 'மருந்துச் சீட்டுகள் எதுவும் இல்லை',
    hi: 'अभी तक कोई पर्चा नहीं',
    te: 'ఇంకా ప్రిస్క్రిప్షన్లు లేవు',
    ml: 'ഇതുവരെ കുറിപ്പടികളില്ല',
    kn: 'ಇನ್ನೂ ಯಾವುದೇ ಔಷಧಿ ಚೀಟಿಗಳಿಲ್ಲ',
  );

  // ── 5. Notifications Screen ───────────────────────────────────────────────
  String get notifications => _t(
    en: 'Notifications',
    ta: 'அறிவிப்புகள்',
    hi: 'सूचनाएं',
    te: 'నోటిఫికేషన్లు',
    ml: 'അറിയിപ്പുകൾ',
    kn: 'ಸೂಚನೆಗಳು',
  );

  String get markAllRead => _t(
    en: 'Mark all read',
    ta: 'அனைத்தும் படித்ததாக குறி',
    hi: 'सभी को पढ़ा हुआ चिह्नित करें',
    te: 'అన్నీ చదివినట్లు గుర్తించు',
    ml: 'എല്ലാം വായിച്ചതായി അടയാളപ്പെടുത്തുക',
    kn: 'ಎಲ್ಲವನ್ನೂ ಓದಿದಂತೆ ಗುರುತಿಸಿ',
  );

  String get markReadShort => _t(
    en: 'Mark read',
    ta: 'படித்தவை',
    hi: 'पढ़ा हुआ',
    te: 'చదివినవి',
    ml: 'വായിച്ചത്',
    kn: 'ಓದಿದವು',
  );

  String get newNotifications => _t(
    en: 'new',
    ta: 'புதியவை',
    hi: 'नई',
    te: 'కొత్తవి',
    ml: 'പുതിയത്',
    kn: 'ಹೊಸದು',
  );

  String get noNotificationsYet => _t(
    en: 'No notifications yet',
    ta: 'அறிவிப்புகள் எதுவும் இல்லை',
    hi: 'अभी तक कोई सूचना नहीं',
    te: 'ఇంకా నోటిఫికేషన్లు లేవు',
    ml: 'ഇതുവരെ അറിയിപ്പുകളില്ല',
    kn: 'ಇನ್ನೂ ಯಾವುದೇ ಸೂಚನೆಗಳಿಲ್ಲ',
  );

  String get alerts => _t(
    en: 'Alerts',
    ta: 'செய்திகள்',
    hi: 'अलर्ट',
    te: 'హెచ్చరికలు',
    ml: 'അറിയിപ്പുകൾ',
    kn: 'ಎಚ್ಚರಿಕೆಗಳು',
  );

  // ── 6. Profile & Settings ─────────────────────────────────────────────────
  String get profileTitle => _t(
    en: 'My Profile',
    ta: 'என் சுயவிவரம்',
    hi: 'मेरी प्रोफ़ाइल',
    te: 'నా ప్రొఫైల్',
    ml: 'എന്റെ പ്രൊഫൈൽ',
    kn: 'ನನ್ನ ಪ್ರೊಫೈಲ್',
  );

  String get preferences => _t(
    en: 'Preferences',
    ta: 'விருப்பத்தேர்வுகள்',
    hi: 'प्राथमिकताएं',
    te: 'ప్రాధాన్యతలు',
    ml: 'മുൻഗണനകൾ',
    kn: 'ಆದ್ಯತೆಗಳು',
  );

  String get preferredLanguage => _t(
    en: 'Preferred Language',
    ta: 'விருப்பமான மொழி',
    hi: 'पसंदीदा भाषा',
    te: 'ఇష్టమైన భాష',
    ml: 'ഇഷ്ടപ്പെട്ട ഭാഷ',
    kn: 'ಆದ್ಯತೆಯ ಭಾಷೆ',
  );

  String get languageSubtitle => _t(
    en: 'Prescriptions and app content will display in your selected language',
    ta: 'மருந்துச் சீட்டுகள் மற்றும் செயலியில் இந்த மொழியில் காண்பிக்கப்படும்',
    hi: 'पर्चे और ऐप की सामग्री आपकी चुनी हुई भाषा में दिखाई देगी',
    te: 'ప్రిస్క్రిప్షన్లు మరియు యాప్ సమాచారం మీరు ఎంచుకున్న భాషలో కనిపిస్తుంది',
    ml: 'കുറിപ്പടികളും ആപ്പിലെ വിവരങ്ങളും നിങ്ങൾ തിരഞ്ഞെടുത്ത ഭാഷയിൽ കാണിക്കും',
    kn: 'ಔಷಧಿ ಚೀಟಿಗಳು ಮತ್ತು ಆ್ಯಪ್ ಮಾಹಿತಿ ನೀವು ಆಯ್ಕೆ ಮಾಡಿದ ಭಾಷೆಯಲ್ಲಿ ಕಾಣಿಸುತ್ತದೆ',
  );

  String get logout => _t(
    en: 'Logout',
    ta: 'வெளியேறு',
    hi: 'लॉग आउट',
    te: 'లాగ్ అవుట్',
    ml: 'ലോഗ് ഔട്ട്',
    kn: 'ಲಾಗ್ ಔಟ್',
  );

  String get myAppointments => _t(
    en: 'My Appointments',
    ta: 'என் முன்பதிவுகள்',
    hi: 'मेरे अपॉइंटमेंट्स',
    te: 'నా అపాయింట్‌మెంట్లు',
    ml: 'എന്റെ അപ്പോയിന്റ്മെന്റുകൾ',
    kn: 'ನನ್ನ ನೇಮಕಾತಿಗಳು',
  );

  String get cancelledAppointments => _t(
    en: 'Cancelled Bookings',
    ta: 'ரத்து செய்யப்பட்டவை',
    hi: 'रद्द की गई बुकिंग',
    te: 'రద్దు చేయబడిన బుకింగ్‌లు',
    ml: 'റദ്ദാക്കിയ ബുക്കിംഗുകൾ',
    kn: 'ರದ್ದಾದ ಬುಕಿಂಗ್‌ಗಳು',
  );

  // ── 7. Common Actions ─────────────────────────────────────────────────────
  String get cancel => _t(
    en: 'Cancel',
    ta: 'ரத்து',
    hi: 'रद्द करें',
    te: 'రద్దు చేయి',
    ml: 'റദ്ദാക്കുക',
    kn: 'ರದ್ದುಮಾಡಿ',
  );

  String get confirm => _t(
    en: 'Confirm',
    ta: 'உறுதி செய்',
    hi: 'पुष्टि करें',
    te: 'నిర్ధారించు',
    ml: 'സ്ഥിരീകരിക്കുക',
    kn: 'ಖಚಿತಪಡಿಸಿ',
  );

  String get close => _t(
    en: 'Close',
    ta: 'மூடு',
    hi: 'बंद करें',
    te: 'మూసివేయి',
    ml: 'അടയ്ക്കുക',
    kn: 'ಮುಚ್ಚಿ',
  );

  String get save => _t(
    en: 'Save',
    ta: 'சேமி',
    hi: 'सहेजें',
    te: 'సేవ్ చేయి',
    ml: 'സേവ് ചെയ്യുക',
    kn: 'ಉಳಿಸಿ',
  );

  String get edit => _t(
    en: 'Edit',
    ta: 'திருத்து',
    hi: 'संपादित करें',
    te: 'సవరించు',
    ml: 'തിരുത്തുക',
    kn: 'ತಿದ್ದುಪಡಿ',
  );

  String get delete => _t(
    en: 'Delete',
    ta: 'நீக்கு',
    hi: 'हटाएं',
    te: 'తొలగించు',
    ml: 'നീക്കം ചെയ്യുക',
    kn: 'ಅಳಿಸಿ',
  );

  String get billsTab => _t(
    en: 'Bills',
    ta: 'பில்கள்',
    hi: 'बिल',
    te: 'బిల్లులు',
    ml: 'ബില്ലുകൾ',
    kn: 'ಬಿಲ್ಲುಗಳು',
  );

  String get noBillsYet => _t(
    en: 'No bills yet',
    ta: 'பில்கள் எதுவும் இல்லை',
    hi: 'अभी तक कोई बिल नहीं',
    te: 'ఇంకా బిల్లులు లేవు',
    ml: 'ബില്ലുകളൊന്നുമില്ല',
    kn: 'ಇನ್ನೂ ಬಿಲ್ಲುಗಳಿಲ್ಲ',
  );

  String get billsAppearHint => _t(
    en: 'Clinic bills shared by your doctor will appear here.',
    ta: 'மருத்துவர் பகிரும் மருத்துவமனை பில்கள் இங்கே தோன்றும்.',
    hi: 'डॉक्टर द्वारा साझा किए गए क्लिनिक बिल यहाँ दिखाई देंगे।',
    te: 'వైద్యుడు పంపిన క్లినిక్ బిల్లులు ఇక్కడ కనిపిస్తాయి.',
    ml: 'ഡോക്ടർ പങ്കിടുന്ന ക്ലിനിക്ക് ബില്ലുകൾ ഇവിടെ കാണാം.',
    kn: 'ವೈದ್ಯರು ಹಂಚಿಕೊಂಡ ಕ್ಲಿನಿಕ್ ಬಿಲ್ಲುಗಳು ಇಲ್ಲಿ ಕಾಣಿಸುತ್ತವೆ.',
  );

  String get paid => _t(
    en: 'Paid',
    ta: 'செலுத்தப்பட்டது',
    hi: 'भुगतान हो गया',
    te: 'చెల్లించబడింది',
    ml: 'അടച്ചു',
    kn: 'ಪಾವತಿಸಲಾಗಿದೆ',
  );

  String get pending => _t(
    en: 'Pending',
    ta: 'நிலுவையில்',
    hi: 'लंबित',
    te: 'పెండింగ్',
    ml: 'തീർപ്പാക്കാത്തത്',
    kn: 'ಬಾಕಿ ಇದೆ',
  );

  String get privacyPolicy => _t(
    en: 'Privacy Policy',
    ta: 'தனியுரிமைக் கொள்கை',
    hi: 'गोपनीयता नीति',
    te: 'గోప్యతా విధానం',
    ml: 'സ്വകാര്യതാ നയം',
    kn: 'ಗೌಪ್ಯತಾ ನೀತಿ',
  );

  String get dataUsage => _t(
    en: 'Data Usage & Security',
    ta: 'தரவு பயன்பாடு & பாதுகாப்பு',
    hi: 'डेटा उपयोग और सुरक्षा',
    te: 'డేటా వినియోగం & భద్రత',
    ml: 'ഡാറ്റ ഉപയോഗവും സുരക്ഷയും',
    kn: 'ಡೇಟಾ ಬಳಕೆ ಮತ್ತು ಭದ್ರತೆ',
  );

  String get termsAndConditions => _t(
    en: 'Terms & Conditions',
    ta: 'விதிமுறைகள் & நிபந்தனைகள்',
    hi: 'नियम और शर्तें',
    te: 'నిబంధనలు & షరతులు',
    ml: 'നിബന്ധനകളും വ്യവസ്ഥകളും',
    kn: 'ನಿಯಮಗಳು ಮತ್ತು ಷರತ್ತುಗಳು',
  );
}

/// Global provider giving access to reactive localized strings.
final appLocalizationsProvider = Provider<AppLocalizations>((ref) {
  final currentLang = ref.watch(languageProvider);
  return AppLocalizations(currentLang.code);
});
