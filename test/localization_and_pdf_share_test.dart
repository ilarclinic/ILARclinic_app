import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/localization/app_localizations.dart';
import 'package:ilarclinic/core/services/prescription_pdf_service.dart';
import 'package:ilarclinic/doctor/data/models/prescription_rx.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppLocalizations Tests', () {
    test('English localization returns standard English UI strings', () {
      final l10nEn = AppLocalizations('en');

      expect(l10nEn.navHome, 'Home');
      expect(l10nEn.navAppointments, 'Appointments');
      expect(l10nEn.navRecords, 'Records');
      expect(l10nEn.navProfile, 'Profile');

      expect(l10nEn.notifications, 'Notifications');
      expect(l10nEn.markAllRead, 'Mark all read');
      expect(l10nEn.markReadShort, 'Mark read');

      expect(l10nEn.records, 'Medical Records');
      expect(l10nEn.prescriptionsTab, 'Prescriptions');
      expect(l10nEn.reportsTab, 'Reports');
      expect(l10nEn.deleteMinsLeft(5), 'Delete (5m left)');
      expect(l10nEn.lockedDoctorOnly, 'Locked (Doctor only)');

      expect(l10nEn.profileTitle, 'My Profile');
      expect(l10nEn.preferredLanguage, 'Preferred Language');
      expect(l10nEn.statusCancelled, 'Cancelled');
      expect(l10nEn.followUpDate, 'Follow-up Date');
    });

    test('Tamil localization returns accurate Tamil UI strings without corruption', () {
      final l10nTa = AppLocalizations('ta');

      expect(l10nTa.navHome, 'முகப்பு');
      expect(l10nTa.navAppointments, 'முன்பதிவுகள்');
      expect(l10nTa.navRecords, 'ஆவணங்கள்');
      expect(l10nTa.navProfile, 'சுயவிவரம்');

      expect(l10nTa.notifications, 'அறிவிப்புகள்');
      expect(l10nTa.markAllRead, 'அனைத்தும் படித்ததாக குறி');
      expect(l10nTa.markReadShort, 'படித்தவை');

      expect(l10nTa.records, 'மருத்துவ ஆவணங்கள்');
      expect(l10nTa.prescriptionsTab, 'மருந்துச் சீட்டுகள்');
      expect(l10nTa.reportsTab, 'ஆய்வு அறிக்கைகள்');
      expect(l10nTa.deleteMinsLeft(3), 'நீக்கலாம் (3 நிமி)');
      expect(l10nTa.lockedDoctorOnly, 'பூட்டப்பட்டது (மருத்துவர் மட்டும்)');

      expect(l10nTa.profileTitle, 'என் சுயவிவரம்');
      expect(l10nTa.preferredLanguage, 'விருப்பமான மொழி');
      expect(l10nTa.statusCancelled, 'ரத்து செய்யப்பட்டது');
      expect(l10nTa.followUpDate, 'மறுபரிசோதனை தேதி');
    });
  });

  group('PrescriptionPdfService PDF Generation Tests', () {
    final testRx = PrescriptionRx(
      id: 'RX-TEST-2026',
      visitId: 'VISIT-001',
      patientId: 'PATIENT-001',
      patientName: 'Adil Khan',
      patientPhone: '+91 98765 43210',
      patientAge: '28',
      patientGender: 'Male',
      doctorId: 'ramprasath',
      doctorName: 'Dr. Ramprasath',
      doctorSpecialty: 'Orthopedic Surgeon',
      doctorRegNo: 'TN-MED-9988',
      diagnosis: 'Acute Lumbar Strain',
      bp: '120/80',
      pulse: '72',
      temperature: '98.4',
      weight: '72',
      spo2: '99',
      medicines: const [
        PrescribedMedicineRx(
          id: 'med_01',
          drugName: 'Tab Paracetamol 650mg',
          dosage: '1 tablet',
          frequency: '1-0-1',
          foodRelation: 'After food',
          duration: '5 days',
          instructions: 'Take with warm water',
        ),
        PrescribedMedicineRx(
          id: 'med_02',
          drugName: 'Tab Pantoprazole 40mg',
          dosage: '1 capsule',
          frequency: '1-0-0',
          foodRelation: 'Before food',
          duration: '5 days',
        ),
      ],
      clinicalNotes: 'Avoid heavy weight lifting. Rest for 3 days.',
      followUpDate: '2026-12-01',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      status: PrescriptionStatus.sent,
      sentAt: DateTime.now(),
    );

    test('generatePdfBytes produces valid PDF byte stream with %PDF- header', () async {
      final Uint8List pdfBytes = await PrescriptionPdfService.generatePdfBytes(
        rx: testRx,
        languageCode: 'en',
      );

      expect(pdfBytes, isNotNull);
      expect(pdfBytes.isNotEmpty, isTrue);
      // Valid PDF documents always start with "%PDF" in ASCII (0x25, 0x50, 0x44, 0x46)
      expect(pdfBytes.length, greaterThan(500));
      expect(pdfBytes[0], 0x25); // '%'
      expect(pdfBytes[1], 0x50); // 'P'
      expect(pdfBytes[2], 0x44); // 'D'
      expect(pdfBytes[3], 0x46); // 'F'
    });

    test('generatePdfBytes handles Tamil language selection gracefully', () async {
      final Uint8List pdfBytes = await PrescriptionPdfService.generatePdfBytes(
        rx: testRx,
        languageCode: 'ta',
      );

      expect(pdfBytes, isNotNull);
      expect(pdfBytes.isNotEmpty, isTrue);
      expect(pdfBytes.length, greaterThan(500));
      expect(pdfBytes[0], 0x25);
      expect(pdfBytes[1], 0x50);
      expect(pdfBytes[2], 0x44);
      expect(pdfBytes[3], 0x46);
    });
  });
}
