import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/services/prescription_pdf_service.dart';
import 'package:ilarclinic/doctor/data/models/prescription_rx.dart';
import 'package:ilarclinic/doctor/ui/consultation/prescription_letterhead_widget.dart';

PrescriptionRx _sampleRx({
  required String doctorId,
  required String doctorName,
  required String qualifications,
  required String specialty,
}) {
  return PrescriptionRx(
    id: 'RX-TEST-001',
    visitId: 'V-001',
    patientId: 'P001',
    patientName: 'Test Patient',
    patientPhone: '+91 9876543210',
    patientAge: '34',
    patientGender: 'Female',
    doctorId: doctorId,
    doctorName: doctorName,
    doctorQualifications: qualifications,
    doctorSpecialty: specialty,
    doctorRegNo: 'TN-12345',
    date: '2026-12-18',
    chiefComplaints: 'Knee pain for 1 week',
    clinicalFindings: 'Mild swelling',
    diagnosis: 'Osteoarthritis',
    medicines: const [
      PrescribedMedicineRx(
        drugName: 'Tab. Paracetamol 500mg',
        dosage: '1 tab',
        frequency: '1-0-1',
        duration: '5 days',
        foodRelation: 'After food',
      ),
    ],
    dietInstructions: 'Rest and warm compress',
    createdAt: DateTime(2026, 12, 18),
    updatedAt: DateTime(2026, 12, 18),
  );
}

void main() {
  testWidgets(
    'Dr. Ramprasath letterhead uses reference Rx and removes digital signature',
    (tester) async {
      final rx = _sampleRx(
        doctorId: 'doc_ramprasath',
        doctorName: 'Prof. Dr. D. R. Ramprasath',
        qualifications: 'MS Ortho., D.Ortho',
        specialty: 'Orthopaedics',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PrescriptionLetterheadWidget(rx: rx),
            ),
          ),
        ),
      );

      expect(find.text('Prof. Dr. D.R.RAMPRASATH'), findsOneWidget);
      expect(find.text('MS Ortho., D.Ortho'), findsOneWidget);
      expect(
        find.text('CHIEF ORTHOPAEDIC SURGEON - GOVT. STANLEY HOSPITAL, CHENNAI'),
        findsOneWidget,
      );
      expect(
        find.text('CONSULTANT : GKM HOSPITAL, NOBLE HOSPITAL, VS HOSPITAL'),
        findsOneWidget,
      );
      expect(find.text('X-RAY FACILITY AVAILABLE'), findsOneWidget);
      expect(find.text('Digitally Signed'), findsNothing);
    },
  );

  testWidgets(
    'Dr. Anuradha letterhead keeps current design and removes digital signature',
    (tester) async {
      final rx = _sampleRx(
        doctorId: 'doc_anuradha',
        doctorName: 'Dr. L. V. Anuradha',
        qualifications: 'MBBS, DGO, DNB (OG), DRM (Germany)',
        specialty: 'Obstetrics & High-Risk Pregnancy Care',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PrescriptionLetterheadWidget(rx: rx),
            ),
          ),
        ),
      );

      expect(find.text('Reg. No. CHEN ALL 2020018492'), findsOneWidget);
      expect(find.text('DR. L. V. ANURADHA'), findsOneWidget);
      expect(find.text('Dr. L. V. Anuradha'), findsNothing);
      expect(find.text('Digitally Signed'), findsNothing);
    },
  );

  test(
    'PrescriptionPdfService generates both full letterhead and preprinted body-only PDFs',
    () async {
      final ramprasathRx = _sampleRx(
        doctorId: 'doc_ramprasath',
        doctorName: 'Prof. Dr. D. R. Ramprasath',
        qualifications: 'MS Ortho., D.Ortho',
        specialty: 'Orthopaedics',
      );
      final anuradhaRx = _sampleRx(
        doctorId: 'doc_anuradha',
        doctorName: 'Dr. L. V. Anuradha',
        qualifications: 'MBBS, DGO',
        specialty: 'Obstetrics & High-Risk Pregnancy Care',
      );

      final rFull = await PrescriptionPdfService.generatePdfBytes(
        rx: ramprasathRx,
        printMode: RxPrintMode.fullDigitalLetterhead,
      );
      final rPrint = await PrescriptionPdfService.generatePdfBytes(
        rx: ramprasathRx,
        printMode: RxPrintMode.preprintedPaperBodyOnly,
      );
      final aFull = await PrescriptionPdfService.generatePdfBytes(
        rx: anuradhaRx,
        printMode: RxPrintMode.fullDigitalLetterhead,
      );
      final aPrint = await PrescriptionPdfService.generatePdfBytes(
        rx: anuradhaRx,
        printMode: RxPrintMode.preprintedPaperBodyOnly,
      );

      expect(rFull, isNotEmpty);
      expect(rPrint, isNotEmpty);
      expect(aFull, isNotEmpty);
      expect(aPrint, isNotEmpty);
    },
  );
}
