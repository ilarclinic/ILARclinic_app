import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../doctor/data/models/prescription_rx.dart';
import 'rx_localization_service.dart';

/// Service responsible for generating and sharing formal ILAR Clinic digital prescription PDFs.
class PrescriptionPdfService {
  PrescriptionPdfService._();

  /// Builds a high-resolution, printable A4 PDF matching the ILAR Clinic official letterhead.
  static Future<Uint8List> generatePdfBytes({
    required PrescriptionRx rx,
    String languageCode = 'en',
  }) async {
    final pdf = pw.Document(
      title: 'ILAR Clinic Prescription - ${rx.id}',
      author: 'ILAR Clinic',
    );

    // Default fonts via Printing with safe offline fallbacks
    pw.Font fontRegular;
    pw.Font fontBold;
    pw.Font fontSemiBold;
    try {
      fontRegular = await PdfGoogleFonts.interRegular();
      fontBold = await PdfGoogleFonts.interBold();
      fontSemiBold = await PdfGoogleFonts.interSemiBold();
    } catch (_) {
      fontRegular = pw.Font.helvetica();
      fontBold = pw.Font.helveticaBold();
      fontSemiBold = pw.Font.helveticaBold();
    }

    final timingBanner = RxLocalizationService.translateTimingBanner(languageCode);
    final clinicTagline = RxLocalizationService.translateClinicTagline(languageCode);
    final isTamil = languageCode.toLowerCase() == 'ta';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // ── 1. Top Timing Banner ──────────────────────────────────────
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                decoration: const pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFF034DA2),
                  borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Text(
                  timingBanner,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    font: fontSemiBold,
                    fontSize: 8.5,
                    color: PdfColors.white,
                  ),
                ),
              ),
              pw.SizedBox(height: 8),

              // ── 2. Clinic Dual-Doctor Header ──────────────────────────────
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  // Left Doctor: Dr. B. Anuradha
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Dr. B. ANURADHA',
                        style: pw.TextStyle(font: fontBold, fontSize: 13, color: const PdfColor.fromInt(0xFF0B254E)),
                      ),
                      pw.Text(
                        'M.S. (OG), D.MAS (GERMANY)',
                        style: pw.TextStyle(font: fontSemiBold, fontSize: 8.5, color: PdfColors.grey800),
                      ),
                      pw.Text(
                        'Consultant Obstetrician & Gynaecologist',
                        style: pw.TextStyle(font: fontRegular, fontSize: 8, color: PdfColors.grey700),
                      ),
                      pw.Text(
                        'Fertility Specialist & Laparoscopic Surgeon',
                        style: pw.TextStyle(font: fontRegular, fontSize: 8, color: PdfColors.grey700),
                      ),
                      pw.Text(
                        'Reg. No: 83526',
                        style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: PdfColors.grey600),
                      ),
                    ],
                  ),

                  // Center Logo & Clinic Title
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text(
                        'ILAR CLINIC',
                        style: pw.TextStyle(
                          font: fontBold,
                          fontSize: 22,
                          color: const PdfColor.fromInt(0xFF034DA2),
                          letterSpacing: 1.5,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        clinicTagline,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: PdfColors.grey700),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Appointment Desk: 95660 24185',
                        style: pw.TextStyle(font: fontBold, fontSize: 8.5, color: const PdfColor.fromInt(0xFF034DA2)),
                      ),
                    ],
                  ),

                  // Right Doctor: Dr. A. Ramprasath
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'Dr. A. RAMPRASATH',
                        style: pw.TextStyle(font: fontBold, fontSize: 13, color: const PdfColor.fromInt(0xFF0B254E)),
                      ),
                      pw.Text(
                        'D.Ortho., DNB (Ortho)',
                        style: pw.TextStyle(font: fontSemiBold, fontSize: 8.5, color: PdfColors.grey800),
                      ),
                      pw.Text(
                        'MNAMS, F.AS (GERMANY), F.AO (SWISS)',
                        style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: PdfColors.grey700),
                      ),
                      pw.Text(
                        'Consultant Orthopaedic, Arthroscopy & Joint Replacement Surgeon',
                        style: pw.TextStyle(font: fontRegular, fontSize: 7, color: PdfColors.grey700),
                      ),
                      pw.Text(
                        'Reg. No: 87910',
                        style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: PdfColors.grey600),
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Divider(color: const PdfColor.fromInt(0xFF034DA2), thickness: 1.5),
              pw.SizedBox(height: 6),

              // ── 3. Patient Demographics Bar ───────────────────────────────
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: const pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFF1F5F9),
                  borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.RichText(
                          text: pw.TextSpan(
                            children: [
                              pw.TextSpan(
                                text: 'Patient: ',
                                style: pw.TextStyle(font: fontBold, fontSize: 9.5, color: PdfColors.black),
                              ),
                              pw.TextSpan(
                                text: rx.patientName,
                                style: pw.TextStyle(font: fontBold, fontSize: 10, color: const PdfColor.fromInt(0xFF034DA2)),
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Age / Sex: ${rx.patientAge.isNotEmpty ? "${rx.patientAge} Yrs" : "Adult"} / ${rx.patientGender}',
                          style: pw.TextStyle(font: fontRegular, fontSize: 8.5, color: PdfColors.grey800),
                        ),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'Date: ${rx.date.isNotEmpty ? rx.date : (rx.createdAt.toString().split(' ').first)}',
                          style: pw.TextStyle(font: fontBold, fontSize: 9, color: PdfColors.black),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Prescription ID: ${rx.id}',
                          style: pw.TextStyle(font: fontRegular, fontSize: 8, color: PdfColors.grey700),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 8),

              // ── 4. Clinical Vitals & Diagnosis ────────────────────────────
              if (rx.bp != null || rx.pulse != null || rx.weight != null)
                pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 6),
                  padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300),
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                    children: [
                      if (rx.bp != null && rx.bp!.isNotEmpty)
                        pw.Text('BP: ${rx.bp} mmHg', style: pw.TextStyle(font: fontSemiBold, fontSize: 8.5)),
                      if (rx.pulse != null && rx.pulse!.isNotEmpty)
                        pw.Text('Pulse: ${rx.pulse} bpm', style: pw.TextStyle(font: fontSemiBold, fontSize: 8.5)),
                      if (rx.weight != null && rx.weight!.isNotEmpty)
                        pw.Text('Weight: ${rx.weight} kg', style: pw.TextStyle(font: fontSemiBold, fontSize: 8.5)),
                      if (rx.temperature != null && rx.temperature!.isNotEmpty)
                        pw.Text('Temp: ${rx.temperature} °F', style: pw.TextStyle(font: fontSemiBold, fontSize: 8.5)),
                    ],
                  ),
                ),

              // Diagnosis Block
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: const pw.BoxDecoration(
                  color: PdfColor.fromInt(0xFFEFF6FF),
                  borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Row(
                  children: [
                    pw.Text(
                      'Diagnosis: ',
                      style: pw.TextStyle(font: fontBold, fontSize: 9.5, color: const PdfColor.fromInt(0xFF1E3A8A)),
                    ),
                    pw.Expanded(
                      child: pw.Text(
                        rx.diagnosis,
                        style: pw.TextStyle(font: fontBold, fontSize: 9.5, color: PdfColors.black),
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 10),

              // ── 5. Prescription Symbol & Medication Table ─────────────────
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text(
                    'Rx',
                    style: pw.TextStyle(font: fontBold, fontSize: 18, color: const PdfColor.fromInt(0xFF034DA2)),
                  ),
                  pw.SizedBox(width: 8),
                  pw.Text(
                    isTamil ? 'மருந்துகள் (Medications):' : 'Prescribed Medications:',
                    style: pw.TextStyle(font: fontBold, fontSize: 11, color: const PdfColor.fromInt(0xFF0B254E)),
                  ),
                ],
              ),
              pw.SizedBox(height: 6),

              // Medication Table
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
                columnWidths: {
                  0: const pw.FixedColumnWidth(24),  // #
                  1: const pw.FlexColumnWidth(3.5), // Brand & Strength
                  2: const pw.FlexColumnWidth(1.4), // Form
                  3: const pw.FlexColumnWidth(1.8), // Frequency
                  4: const pw.FlexColumnWidth(1.4), // Duration
                  5: const pw.FlexColumnWidth(2.0), // Timing / Instructions
                },
                children: [
                  // Table Header
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF034DA2)),
                    children: [
                      _th('#', fontBold),
                      _th(isTamil ? 'மருந்துப் பெயர்' : 'Medicine & Strength', fontBold),
                      _th(isTamil ? 'வகை' : 'Form', fontBold),
                      _th(isTamil ? 'அளவு (வேளை)' : 'Frequency', fontBold),
                      _th(isTamil ? 'நாட்கள்' : 'Duration', fontBold),
                      _th(isTamil ? 'உட்கொள்ளும் முறை' : 'Timing', fontBold),
                    ],
                  ),
                  // Table Rows
                  for (int i = 0; i < rx.medicines.length; i++)
                    _buildMedRow(i + 1, rx.medicines[i], fontRegular, fontBold, isTamil, languageCode),
                ],
              ),
              pw.SizedBox(height: 12),

              // ── 6. Clinical Advice & Diet Instructions ────────────────────
              if (rx.dietInstructions != null && rx.dietInstructions!.isNotEmpty) ...[
                pw.Text(
                  isTamil ? 'மருத்துவர் அறிவுரைகள் (Advice):' : 'Advice & Instructions:',
                  style: pw.TextStyle(font: fontBold, fontSize: 9.5, color: const PdfColor.fromInt(0xFF0B254E)),
                ),
                pw.SizedBox(height: 3),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(6),
                  decoration: const pw.BoxDecoration(
                    color: PdfColor.fromInt(0xFFF8FAFC),
                    borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
                  ),
                  child: pw.Text(
                    rx.dietInstructions!,
                    style: pw.TextStyle(font: fontRegular, fontSize: 8.5, color: PdfColors.grey900),
                  ),
                ),
                pw.SizedBox(height: 8),
              ],

              // ── 7. Follow-up Review Notice ────────────────────────────────
              if (rx.followUpDate != null && rx.followUpDate!.isNotEmpty) ...[
                pw.Container(
                  padding: const pw.EdgeInsets.all(6),
                  decoration: pw.BoxDecoration(
                    color: const PdfColor.fromInt(0xFFFEF3C7),
                    borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                    border: pw.Border.all(color: const PdfColor.fromInt(0xFFF59E0B), width: 0.8),
                  ),
                  child: pw.Row(
                    children: [
                      pw.Text(
                        isTamil
                            ? 'மறுபரிசோதனை தேதி (Review on): ${rx.followUpDate}'
                            : 'Follow-up Review Date: ${rx.followUpDate}',
                        style: pw.TextStyle(font: fontBold, fontSize: 9, color: const PdfColor.fromInt(0xFF92400E)),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 12),
              ],

              pw.Spacer(),

              // ── 8. Doctor Signature & Clinic Stamp ────────────────────────
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Clinic Addresses:',
                        style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: PdfColors.grey800),
                      ),
                      pw.Text(
                        '1. Main Branch: 12, Paper Mills Road, Perambur, Chennai - 600011',
                        style: pw.TextStyle(font: fontRegular, fontSize: 7, color: PdfColors.grey700),
                      ),
                      pw.Text(
                        '2. Branch 2: National Highway, Kavaraipettai - 601206',
                        style: pw.TextStyle(font: fontRegular, fontSize: 7, color: PdfColors.grey700),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Container(
                        width: 110,
                        decoration: const pw.BoxDecoration(
                          border: pw.Border(top: pw.BorderSide(color: PdfColors.grey500, width: 1)),
                        ),
                        padding: const pw.EdgeInsets.only(top: 4),
                        child: pw.Column(
                          children: [
                            pw.Text(
                              rx.doctorName,
                              style: pw.TextStyle(font: fontBold, fontSize: 8.5, color: const PdfColor.fromInt(0xFF034DA2)),
                            ),
                            pw.Text(
                              'Authorized Signatory',
                              style: pw.TextStyle(font: fontRegular, fontSize: 7, color: PdfColors.grey600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Center(
                child: pw.Text(
                  'This is an official digital prescription issued via ILAR Clinic Portal.',
                  style: pw.TextStyle(font: fontRegular, fontSize: 7, color: PdfColors.grey500),
                ),
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _th(String text, pw.Font font) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: pw.Text(
        text,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(font: font, fontSize: 8, color: PdfColors.white),
      ),
    );
  }

  static pw.TableRow _buildMedRow(
    int index,
    PrescribedMedicineRx med,
    pw.Font fontRegular,
    pw.Font fontBold,
    bool isTamil,
    String lang,
  ) {
    final formName = RxLocalizationService.translateForm(med.form, lang);
    final freq = RxLocalizationService.translateFrequency(med.frequency, lang);
    final timing = RxLocalizationService.translateTiming(med.timing, lang);

    return pw.TableRow(
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.all(4),
          child: pw.Text('$index', textAlign: pw.TextAlign.center, style: pw.TextStyle(font: fontRegular, fontSize: 8)),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(4),
          child: pw.Text('${med.brandName} ${med.strength}', style: pw.TextStyle(font: fontBold, fontSize: 8.5)),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(4),
          child: pw.Text(formName, textAlign: pw.TextAlign.center, style: pw.TextStyle(font: fontRegular, fontSize: 8)),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(4),
          child: pw.Text(freq, textAlign: pw.TextAlign.center, style: pw.TextStyle(font: fontBold, fontSize: 8)),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(4),
          child: pw.Text(med.duration, textAlign: pw.TextAlign.center, style: pw.TextStyle(font: fontRegular, fontSize: 8)),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(4),
          child: pw.Text(timing, style: pw.TextStyle(font: fontRegular, fontSize: 8)),
        ),
      ],
    );
  }

  /// Generates the PDF document and launches the native share sheet with the .pdf file.
  static Future<void> sharePrescriptionPdf({
    required PrescriptionRx rx,
    String languageCode = 'en',
  }) async {
    final bytes = await generatePdfBytes(rx: rx, languageCode: languageCode);
    final fileName = 'ILAR_Prescription_${rx.id}.pdf';

    await Printing.sharePdf(
      bytes: bytes,
      filename: fileName,
    );
  }
}
