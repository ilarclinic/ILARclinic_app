import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/language_provider.dart';

/// Centralized dynamic localization dictionary for the ILAR Clinic patient portal.
/// Defaults to English ('en') and seamlessly adapts when the user selects
/// Tamil ('ta'), Hindi ('hi'), Telugu ('te'), Malayalam ('ml'), or Kannada ('kn').
class AppLocalizations {
  final String languageCode;

  const AppLocalizations(this.languageCode);

  bool get isTamil => languageCode == 'ta';
  bool get isHindi => languageCode == 'hi';
  bool get isTelugu => languageCode == 'te';
  bool get isMalayalam => languageCode == 'ml';
  bool get isKannada => languageCode == 'kn';

  // ── 1. Navigation Shell ───────────────────────────────────────────────────
  String get navHome => isTamil ? 'முகப்பு' : 'Home';
  String get navAppointments => isTamil ? 'முன்பதிவுகள்' : 'Appointments';
  String get navRecords => isTamil ? 'ஆவணங்கள்' : 'Records';
  String get navProfile => isTamil ? 'சுயவிவரம்' : 'Profile';

  // ── 2. Home Screen ────────────────────────────────────────────────────────
  String get greetingMorning => isTamil ? 'காலை வணக்கம்' : 'Good Morning';
  String get greetingAfternoon => isTamil ? 'மதிய வணக்கம்' : 'Good Afternoon';
  String get greetingEvening => isTamil ? 'மாலை வணக்கம்' : 'Good Evening';
  String get bookAppointmentCta => isTamil ? 'முன்பதிவு செய்ய' : 'Book Appointment';
  String get ourDoctors => isTamil ? 'எங்கள் மருத்துவர்கள்' : 'Our Doctors';
  String get clinicServices => isTamil ? 'சிகிச்சை சேவைகள்' : 'Clinic Services';
  String get upcomingAppointments => isTamil ? 'அடுத்த முன்பதிவுகள்' : 'Upcoming Appointments';
  String get pastAppointments => isTamil ? 'கடந்த முன்பதிவுகள்' : 'Past Appointments';
  String get viewAll => isTamil ? 'அனைத்தும்' : 'View All';
  String get specialistConsultation => isTamil ? 'சிறப்பு மருத்துவர் ஆலோசனை' : 'Specialist Consultation';
  String get scheduleVisit => isTamil ? 'நேரத்தை தேர்வு செய்க' : 'Schedule a Visit';

  // ── 3. Appointments Screen & Status Chips ────────────────────────────────
  String get statusConfirmed => isTamil ? 'உறுதியானது' : 'Confirmed';
  String get statusPending => isTamil ? 'நிலுவையில்' : 'Pending';
  String get statusCancelled => isTamil ? 'ரத்து செய்யப்பட்டது' : 'Cancelled';
  String get statusCompleted => isTamil ? 'முடிந்தது' : 'Completed';
  String get cancelBooking => isTamil ? 'ரத்து செய்' : 'Cancel Booking';
  String get getDirections => isTamil ? 'வழித்தடம்' : 'Get Directions';
  String get addToCalendar => isTamil ? 'காலண்டர்' : 'Add to Calendar';
  String get followUpDate => isTamil ? 'மறுபரிசோதனை தேதி' : 'Follow-up Date';
  String get noAppointmentsFound => isTamil ? 'முன்பதிவுகள் எதுவும் இல்லை' : 'No appointments found';

  // ── 4. Records & Medical Reports ─────────────────────────────────────────
  String get records => isTamil ? 'மருத்துவ ஆவணங்கள்' : 'Medical Records';
  String get prescriptionsTab => isTamil ? 'மருந்துச் சீட்டுகள்' : 'Prescriptions';
  String get reportsTab => isTamil ? 'ஆய்வு அறிக்கைகள்' : 'Reports';
  String get uploadReport => isTamil ? 'அறிக்கை பதிவேற்றுக' : 'Upload Report';
  String get uploadedBy => isTamil ? 'பதிவேற்றியவர்' : 'Uploaded by';
  String get uploadedByYou => isTamil ? 'நீங்கள்' : 'You';
  String get deleteAction => isTamil ? 'நீக்கு' : 'Delete';
  String deleteMinsLeft(int mins) => isTamil ? 'நீக்கலாம் ($mins நிமி)' : 'Delete (${mins}m left)';
  String get lockedDoctorOnly => isTamil ? 'பூட்டப்பட்டது (மருத்துவர் மட்டும்)' : 'Locked (Doctor only)';
  String get shareAsPdf => isTamil ? 'PDF ஆக பகிரவும்' : 'Share as PDF';
  String get generatingPdf => isTamil ? 'PDF உருவாக்கப்படுகிறது...' : 'Generating PDF prescription...';
  String get noPrescriptionsYet => isTamil ? 'மருந்துச் சீட்டுகள் எதுவும் இல்லை' : 'No prescriptions yet';
  String get noReportsYet => isTamil ? 'ஆய்வு அறிக்கைகள் எதுவும் இல்லை' : 'No medical reports yet';

  // ── 5. Notifications Screen ───────────────────────────────────────────────
  String get notifications => isTamil ? 'அறிவிப்புகள்' : 'Notifications';
  String get markAllRead => isTamil ? 'அனைத்தும் படித்ததாக குறி' : 'Mark all read';
  String get markReadShort => isTamil ? 'படித்தவை' : 'Mark read';
  String get newNotifications => isTamil ? 'புதியவை' : 'new';
  String get noNotificationsYet => isTamil ? 'அறிவிப்புகள் எதுவும் இல்லை' : 'No notifications yet';
  String get alerts => isTamil ? 'செய்திகள்' : 'Alerts';

  // ── 6. Profile & Settings ─────────────────────────────────────────────────
  String get profileTitle => isTamil ? 'என் சுயவிவரம்' : 'My Profile';
  String get preferences => isTamil ? 'விருப்பத்தேர்வுகள்' : 'Preferences';
  String get preferredLanguage => isTamil ? 'விருப்பமான மொழி' : 'Preferred Language';
  String get languageSubtitle => isTamil
      ? 'மருந்துச் சீட்டுகள் மற்றும் செயலியில் இந்த மொழியில் காண்பிக்கப்படும்'
      : 'Prescriptions and app content will display in your selected language';
  String get logout => isTamil ? 'வெளியேறு' : 'Logout';
  String get myAppointments => isTamil ? 'என் முன்பதிவுகள்' : 'My Appointments';
  String get cancelledAppointments => isTamil ? 'ரத்து செய்யப்பட்டவை' : 'Cancelled Bookings';

  // ── 7. Common Actions ─────────────────────────────────────────────────────
  String get cancel => isTamil ? 'ரத்து' : 'Cancel';
  String get confirm => isTamil ? 'உறுதி செய்' : 'Confirm';
  String get close => isTamil ? 'மூடு' : 'Close';
  String get save => isTamil ? 'சேமி' : 'Save';
  String get edit => isTamil ? 'திருத்து' : 'Edit';
  String get delete => isTamil ? 'நீக்கு' : 'Delete';
}

/// Global provider giving access to reactive localized strings.
final appLocalizationsProvider = Provider<AppLocalizations>((ref) {
  final currentLang = ref.watch(languageProvider);
  return AppLocalizations(currentLang.code);
});
