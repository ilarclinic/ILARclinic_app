import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../doctor/data/models/prescription_rx.dart';
import '../../receptionist/ui/shared/rx_formatters.dart';
import 'rx_localization_service.dart';

/// Controls whether the generated prescription PDF includes the full branded
/// clinic letterhead or only the clinical body positioned inside the blank space
/// of pre-printed clinic stationery.
enum RxPrintMode {
  fullDigitalLetterhead,
  preprintedPaperBodyOnly,
}

/// Service responsible for generating and sharing formal ILAR Clinic digital prescription PDFs
/// matching the exact 1:1 A4 letterhead layout of [PrescriptionLetterheadWidget].
class PrescriptionPdfService {
  PrescriptionPdfService._();

  static const _primaryBlue = PdfColor.fromInt(0xFF034DA2);
  static const _ramprasathPurple = PdfColor.fromInt(0xFF6B3FA0);
  static const _ramprasathGreenBar = PdfColor.fromInt(0xFF52B74A);
  static const _ramprasathPurpleBar = PdfColor.fromInt(0xFF8561A8);
  static const _borderGray = PdfColor.fromInt(0xFFCBD5E1);
  static const _dividerGray = PdfColor.fromInt(0xFFE2E8F0);
  static const _textDark = PdfColor.fromInt(0xFF0F172A);
  static const _textBody = PdfColor.fromInt(0xFF1E293B);
  static const _textMuted = PdfColor.fromInt(0xFF475569);
  static const _textSubtle = PdfColor.fromInt(0xFF64748B);
  static const _textLight = PdfColor.fromInt(0xFF94A3B8);
  static const _amberText = PdfColor.fromInt(0xFFB45309);
  static const _softBlueBg = PdfColor.fromInt(0xFFEFF6FF);
  static const _procBg = PdfColor.fromInt(0xFFFEF2F2);
  static const _procBorder = PdfColor.fromInt(0xFFFECACA);
  static const _procTitle = PdfColor.fromInt(0xFFDC2626);
  static const _procBody = PdfColor.fromInt(0xFF991B1B);
  static const _procSub = PdfColor.fromInt(0xFF7F1D1D);

  static Future<pw.Font?> _tryFont(Future<pw.Font> Function() loader) async {
    try {
      return await loader();
    } catch (_) {
      return null;
    }
  }

  static bool isRamprasathRx(PrescriptionRx rx) {
    final id = rx.doctorId.toLowerCase();
    final name = rx.doctorName.toLowerCase();
    final spec = rx.doctorSpecialty.toLowerCase();
    return id.contains('ramprasath') ||
        name.contains('ramprasath') ||
        spec.contains('ortho');
  }

  /// Builds an ISO 216 A4 PDF matching [PrescriptionLetterheadWidget] 1:1,
  /// or in [RxPrintMode.preprintedPaperBodyOnly] renders only the clinical
  /// content inside the blank printable zone of pre-printed Rx paper.
  static Future<Uint8List> generatePdfBytes({
    required PrescriptionRx rx,
    String languageCode = 'en',
    RxPrintMode printMode = RxPrintMode.fullDigitalLetterhead,
  }) async {
    final lang = languageCode.toLowerCase();
    final isOrtho = rx.doctorSpecialty.toLowerCase().contains('ortho');
    final isRamprasath = isRamprasathRx(rx);

    final fontRegular =
        await _tryFont(PdfGoogleFonts.interRegular) ?? pw.Font.helvetica();
    final fontSemiBold =
        await _tryFont(PdfGoogleFonts.interSemiBold) ?? pw.Font.helveticaBold();
    final fontBold =
        await _tryFont(PdfGoogleFonts.interBold) ?? pw.Font.helveticaBold();
    final fontItalic = pw.Font.helveticaOblique();

    // Load regional Noto Sans fallback fonts when exporting localized Rx PDFs.
    final fallbackFonts = <pw.Font>[];
    if (lang == 'ta') {
      final f1 = await _tryFont(PdfGoogleFonts.notoSansTamilRegular);
      final f2 = await _tryFont(PdfGoogleFonts.notoSansTamilBold);
      if (f1 != null) fallbackFonts.add(f1);
      if (f2 != null) fallbackFonts.add(f2);
    } else if (lang == 'hi') {
      final f1 = await _tryFont(PdfGoogleFonts.notoSansDevanagariRegular);
      final f2 = await _tryFont(PdfGoogleFonts.notoSansDevanagariBold);
      if (f1 != null) fallbackFonts.add(f1);
      if (f2 != null) fallbackFonts.add(f2);
    } else if (lang == 'te') {
      final f1 = await _tryFont(PdfGoogleFonts.notoSansTeluguRegular);
      final f2 = await _tryFont(PdfGoogleFonts.notoSansTeluguBold);
      if (f1 != null) fallbackFonts.add(f1);
      if (f2 != null) fallbackFonts.add(f2);
    } else if (lang == 'ml') {
      final f1 = await _tryFont(PdfGoogleFonts.notoSansMalayalamRegular);
      final f2 = await _tryFont(PdfGoogleFonts.notoSansMalayalamBold);
      if (f1 != null) fallbackFonts.add(f1);
      if (f2 != null) fallbackFonts.add(f2);
    } else if (lang == 'kn') {
      final f1 = await _tryFont(PdfGoogleFonts.notoSansKannadaRegular);
      final f2 = await _tryFont(PdfGoogleFonts.notoSansKannadaBold);
      if (f1 != null) fallbackFonts.add(f1);
      if (f2 != null) fallbackFonts.add(f2);
    }

    pw.MemoryImage? logoImage;
    try {
      final data = await rootBundle
          .load('assets/logo/ilar_clinic_logo_png_192x192.png');
      logoImage = pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      logoImage = null;
    }

    final pdf = pw.Document(
      title: 'ILAR Clinic Prescription - ${rx.id}',
      author: 'ILAR Clinic',
      theme: pw.ThemeData.withFont(
        base: fontRegular,
        bold: fontBold,
        italic: fontItalic,
        fontFallback: fallbackFonts,
      ),
    );

    final ageStr = RxLocalizationService.translateAge(rx.patientAge, lang);
    final patientMeta =
        '${rx.patientName} (${ageStr.isNotEmpty ? ageStr : RxLocalizationService.translateAdultOrChild(true, lang)} / ${RxLocalizationService.translateGender(rx.patientGender, lang)})';

    final vitalsParts = <String>[];
    if (rx.bp != null && rx.bp!.trim().isNotEmpty) {
      vitalsParts.add(
        '${RxLocalizationService.translateVitalLabel("BP", lang)} ${rx.bp!.trim()} mmHg',
      );
    }
    if (rx.pulse != null && rx.pulse!.trim().isNotEmpty) {
      vitalsParts.add(
        '${RxLocalizationService.translateVitalLabel("Pulse", lang)} ${rx.pulse!.trim()} bpm',
      );
    }
    if (rx.spo2 != null && rx.spo2!.trim().isNotEmpty) {
      vitalsParts.add(
        '${RxLocalizationService.translateVitalLabel("SpO2", lang)} ${rx.spo2!.trim()}%',
      );
    }
    if (rx.temperature != null && rx.temperature!.trim().isNotEmpty) {
      vitalsParts.add(
        '${RxLocalizationService.translateVitalLabel("Temp", lang)} ${rx.temperature!.trim()}°F',
      );
    }
    if (rx.weight != null && rx.weight!.trim().isNotEmpty) {
      vitalsParts.add(
        '${RxLocalizationService.translateVitalLabel("Wt", lang)} ${rx.weight!.trim()} kg',
      );
    }

    // Build the clinical body once and reuse across both full letterhead and
    // pre-printed paper print modes.
    List<pw.Widget> buildClinicalBody() {
      return [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: pw.Text(
                patientMeta,
                style: pw.TextStyle(
                  font: fontBold,
                  fontSize: 13.5,
                  color: _textDark,
                ),
              ),
            ),
            pw.Text(
              rx.date.isNotEmpty ? rx.date : 'Recorded',
              style: pw.TextStyle(
                font: fontSemiBold,
                fontSize: 11,
                color: _textSubtle,
              ),
            ),
          ],
        ),

                      if (vitalsParts.isNotEmpty)
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(top: 8, bottom: 12),
                          child: pw.Text(
                            vitalsParts.join(' | '),
                            style: pw.TextStyle(
                              font: fontRegular,
                              fontSize: 10.5,
                              color: _textMuted,
                            ),
                          ),
                        )
                      else
                        pw.SizedBox(height: 10),

                      // Examination & Clinical Findings
                      pw.Text(
                        RxLocalizationService.translateSectionTitle(
                          'Examination & Clinical Findings',
                          lang,
                        ),
                        style: pw.TextStyle(
                          font: fontBold,
                          fontSize: 12,
                          color: _primaryBlue,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      if (rx.chiefComplaints.trim().isNotEmpty) ...[
                        pw.Text(
                          '${RxLocalizationService.translateClinicalLabel("Complaints:", lang)} ${rx.chiefComplaints.trim()}',
                          style: pw.TextStyle(
                            font: fontSemiBold,
                            fontSize: 11,
                            color: _textBody,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                      ],
                      if (rx.diagnosis.trim().isNotEmpty) ...[
                        pw.Text(
                          '${RxLocalizationService.translateClinicalLabel("Diagnosis:", lang)} ${rx.diagnosis.trim()}',
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: 11.5,
                            color: _primaryBlue,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                      ],
                      if (rx.clinicalFindings != null &&
                          rx.clinicalFindings!.trim().isNotEmpty) ...[
                        pw.Text(
                          '${RxLocalizationService.translateClinicalLabel("Findings:", lang)} ${rx.clinicalFindings!.trim()}',
                          style: pw.TextStyle(
                            font: fontRegular,
                            fontSize: 11,
                            color: _textBody,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                      ],
                      if (rx.jointExamination != null &&
                          rx.jointExamination!.joint != null) ...[
                        pw.Text(
                          '${RxLocalizationService.translateClinicalLabel("Joint:", lang)} ${rx.jointExamination!.joint}'
                          '${rx.jointExamination!.rangeOfMotion != null ? " · ${RxLocalizationService.translateClinicalLabel('ROM:', lang)} ${rx.jointExamination!.rangeOfMotion}" : ""}'
                          '${rx.jointExamination!.hasTenderness ? " · ${RxLocalizationService.translateClinicalLabel('Tenderness: Present', lang)}" : ""}'
                          '${rx.jointExamination!.hasSwelling ? " · ${RxLocalizationService.translateClinicalLabel('Swelling: Present', lang)}" : ""}',
                          style: pw.TextStyle(
                            font: fontRegular,
                            fontSize: 11,
                            color: _textBody,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                      ],
                      if (rx.obstetricDetails != null &&
                          (rx.obstetricDetails!.lmp != null ||
                              rx.obstetricDetails!.edd != null ||
                              rx.obstetricDetails!.gestationalAge != null ||
                              rx.obstetricDetails!.gravida != null)) ...[
                        pw.Text(
                          [
                            RxLocalizationService.translateClinicalLabel("Obstetrics:", lang),
                            if (rx.obstetricDetails!.lmp != null)
                              'LMP ${RxFormatters.formatDateFull(rx.obstetricDetails!.lmp!)}',
                            if (rx.obstetricDetails!.edd != null)
                              'EDD ${RxFormatters.formatDateFull(rx.obstetricDetails!.edd!)}',
                            if (rx.obstetricDetails!.gestationalAge != null &&
                                rx.obstetricDetails!.gestationalAge!.isNotEmpty)
                              'GA ${rx.obstetricDetails!.gestationalAge}',
                            'G${rx.obstetricDetails!.gravida ?? 0} P${rx.obstetricDetails!.para ?? 0} '
                                'L${rx.obstetricDetails!.living ?? 0} A${rx.obstetricDetails!.abortions ?? 0}',
                          ].join(' · '),
                          style: pw.TextStyle(
                            font: fontRegular,
                            fontSize: 11,
                            color: _textBody,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                      ],
                      if (rx.medicalHistory != null &&
                          rx.medicalHistory!.trim().isNotEmpty) ...[
                        pw.Text(
                          '${RxLocalizationService.translateClinicalLabel("Medical History:", lang)} ${rx.medicalHistory!.trim()}',
                          style: pw.TextStyle(
                            font: fontRegular,
                            fontSize: 11,
                            color: _textMuted,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                      ],
                      if (rx.surgicalHistory != null &&
                          rx.surgicalHistory!.trim().isNotEmpty) ...[
                        pw.Text(
                          '${RxLocalizationService.translateClinicalLabel("Surgical History:", lang)} ${rx.surgicalHistory!.trim()}',
                          style: pw.TextStyle(
                            font: fontRegular,
                            fontSize: 11,
                            color: _textMuted,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                      ],
                      if (rx.familyHistory != null &&
                          rx.familyHistory!.trim().isNotEmpty) ...[
                        pw.Text(
                          '${RxLocalizationService.translateClinicalLabel("Family History:", lang)} ${rx.familyHistory!.trim()}',
                          style: pw.TextStyle(
                            font: fontRegular,
                            fontSize: 11,
                            color: _textMuted,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                      ],
                      if (rx.menstrualHistory != null &&
                          rx.menstrualHistory!.trim().isNotEmpty) ...[
                        pw.Text(
                          '${RxLocalizationService.translateClinicalLabel("Menstrual History:", lang)} ${rx.menstrualHistory!.trim()}',
                          style: pw.TextStyle(
                            font: fontRegular,
                            fontSize: 11,
                            color: _textMuted,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                      ],
                      if (rx.obstetricHistory != null &&
                          rx.obstetricHistory!.trim().isNotEmpty) ...[
                        pw.Text(
                          '${RxLocalizationService.translateClinicalLabel("Obstetric History:", lang)} ${rx.obstetricHistory!.trim()}',
                          style: pw.TextStyle(
                            font: fontRegular,
                            fontSize: 11,
                            color: _textMuted,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                      ],
                      pw.SizedBox(height: 14),

                      // ── 5. Rx Medications 4-Column Table ─────────────────
                      if (rx.medicines.isNotEmpty) ...[
                        pw.Text(
                          RxLocalizationService.translateSectionTitle(
                            '℞ Medications',
                            lang,
                          ),
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: 12,
                            color: _primaryBlue,
                          ),
                        ),
                        pw.SizedBox(height: 6),
                        pw.Table(
                          columnWidths: {
                            0: const pw.FlexColumnWidth(4.5),
                            1: const pw.FlexColumnWidth(1.8),
                            2: const pw.FlexColumnWidth(2.5),
                            3: const pw.FlexColumnWidth(1.2),
                          },
                          children: [
                            pw.TableRow(
                              decoration: const pw.BoxDecoration(
                                border: pw.Border(
                                  bottom: pw.BorderSide(color: _dividerGray),
                                ),
                              ),
                              children: [
                                _tableHeader(
                                  RxLocalizationService.translateTableHeader(
                                    'Medicine',
                                    lang,
                                  ),
                                  fontRegular,
                                ),
                                _tableHeader(
                                  RxLocalizationService.translateTableHeader(
                                    'Dose',
                                    lang,
                                  ),
                                  fontRegular,
                                ),
                                _tableHeader(
                                  RxLocalizationService.translateTableHeader(
                                    'Timing',
                                    lang,
                                  ),
                                  fontRegular,
                                ),
                                _tableHeader(
                                  RxLocalizationService.translateTableHeader(
                                    'Days',
                                    lang,
                                  ),
                                  fontRegular,
                                ),
                              ],
                            ),
                            ...rx.medicines.map(
                              (m) => pw.TableRow(
                                children: [
                                  pw.Padding(
                                    padding: const pw.EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    child: pw.Text(
                                      '${RxLocalizationService.translateForm(m.form, lang)} ${m.brandName} ${m.strength}',
                                      style: pw.TextStyle(
                                        font: fontSemiBold,
                                        fontSize: 11,
                                        color: _textBody,
                                      ),
                                    ),
                                  ),
                                  pw.Padding(
                                    padding: const pw.EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    child: pw.Text(
                                      RxLocalizationService.translateFrequency(
                                        m.frequency,
                                        lang,
                                      ),
                                      style: pw.TextStyle(
                                        font: fontRegular,
                                        fontSize: 11,
                                        color: _textMuted,
                                      ),
                                    ),
                                  ),
                                  pw.Padding(
                                    padding: const pw.EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    child: pw.Text(
                                      RxLocalizationService.translateTiming(
                                        m.timing,
                                        lang,
                                      ),
                                      style: pw.TextStyle(
                                        font: fontRegular,
                                        fontSize: 11,
                                        color: _textMuted,
                                      ),
                                    ),
                                  ),
                                  pw.Padding(
                                    padding: const pw.EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    child: pw.Text(
                                      m.duration.replaceAll(
                                        RegExp(r'[^0-9]'),
                                        '',
                                      ),
                                      style: pw.TextStyle(
                                        font: fontRegular,
                                        fontSize: 11,
                                        color: _textMuted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        pw.SizedBox(height: 12),
                      ],

                      // ── 6. Procedure Advised ─────────────────────────────
                      if (rx.procedureAdvised != null &&
                          rx.procedureAdvised!.trim().isNotEmpty) ...[
                        pw.Container(
                          width: double.infinity,
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: pw.BoxDecoration(
                            color: _procBg,
                            borderRadius: pw.BorderRadius.circular(6),
                            border: pw.Border.all(color: _procBorder),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Row(
                                children: [
                                  pw.Text(
                                    RxLocalizationService.translateSectionTitle(
                                      'Procedure Advised:',
                                      lang,
                                    ),
                                    style: pw.TextStyle(
                                      font: fontBold,
                                      fontSize: 11,
                                      color: _procTitle,
                                    ),
                                  ),
                                  pw.SizedBox(width: 6),
                                  pw.Expanded(
                                    child: pw.Text(
                                      rx.procedureAdvised!.trim(),
                                      style: pw.TextStyle(
                                        font: fontBold,
                                        fontSize: 11.5,
                                        color: _procBody,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (rx.procedureTentativeDate != null) ...[
                                pw.SizedBox(height: 3),
                                pw.Text(
                                  '${RxLocalizationService.translateTentativeDate(lang)} ${rx.procedureTentativeDate!.day}/${rx.procedureTentativeDate!.month}/${rx.procedureTentativeDate!.year}',
                                  style: pw.TextStyle(
                                    font: fontRegular,
                                    fontSize: 10,
                                    color: _procSub,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        pw.SizedBox(height: 12),
                      ],

                      // ── 7. Investigations Advised ────────────────────────
                      if (rx.investigationsAdvised.isNotEmpty) ...[
                        pw.Text(
                          RxLocalizationService.translateSectionTitle(
                            'Investigations Advised',
                            lang,
                          ),
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: 12,
                            color: _primaryBlue,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          rx.investigationsAdvised
                              .map(
                                (inv) =>
                                    RxLocalizationService.translateInvestigation(
                                  inv,
                                  lang,
                                ),
                              )
                              .join(', '),
                          style: pw.TextStyle(
                            font: fontSemiBold,
                            fontSize: 11,
                            color: _textBody,
                            lineSpacing: 3,
                          ),
                        ),
                        pw.SizedBox(height: 12),
                      ],

                      // ── 8. Advice / Diet Instructions ────────────────────
                      if (rx.dietInstructions != null &&
                          rx.dietInstructions!.trim().isNotEmpty) ...[
                        pw.Text(
                          '${RxLocalizationService.translateSectionTitle("Advice:", lang)} ${RxLocalizationService.translateAdvice(rx.dietInstructions!.trim(), lang)}',
                          style: pw.TextStyle(
                            font: fontSemiBold,
                            fontSize: 11,
                            color: _textBody,
                          ),
                        ),
                        pw.SizedBox(height: 10),
                      ],

                      // ── 9. Follow-up Pill ────────────────────────────────
                      if (rx.followUpDate != null &&
                          rx.followUpDate!.isNotEmpty) ...[
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: pw.BoxDecoration(
                            color: _softBlueBg,
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Text(
                            RxLocalizationService.translateFollowUp(
                              rx.followUpDate!,
                              lang,
                            ),
                            style: pw.TextStyle(
                              font: fontBold,
                              fontSize: 10.5,
                              color: _primaryBlue,
                            ),
                          ),
                        ),
                        pw.SizedBox(height: 12),
                      ] else if (rx.followUpDays != null) ...[
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: pw.BoxDecoration(
                            color: _softBlueBg,
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Text(
                            RxLocalizationService.translateFollowUp(
                              'Review after ${rx.followUpDays} days',
                              lang,
                            ),
                            style: pw.TextStyle(
                              font: fontBold,
                              fontSize: 10.5,
                              color: _primaryBlue,
                            ),
                          ),
                        ),
                        pw.SizedBox(height: 12),
                      ],
      ];
    }

    if (printMode == RxPrintMode.preprintedPaperBodyOnly) {
      // Pre-printed stationery already has headers & footers; print only the
      // clinical body strictly inside the blank white printable zone.
      final topMargin = isRamprasath ? 122.0 : 136.0;
      final bottomMargin = isRamprasath ? 110.0 : 82.0;
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.copyWith(
            marginTop: topMargin,
            marginBottom: bottomMargin,
            marginLeft: 28,
            marginRight: 28,
          ),
          build: (_) => buildClinicalBody(),
        ),
      );
      return pdf.save();
    }

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (pw.Context context) {
          return pw.Container(
            width: double.infinity,
            height: double.infinity,
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              border: pw.Border.all(color: _borderGray, width: 1),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (isRamprasath)
                  _buildRamprasathPdfHeader(
                    logoImage: logoImage,
                    fontBold: fontBold,
                    fontSemiBold: fontSemiBold,
                    fontItalic: fontItalic,
                  )
                else ...[
                  // ── 1. Top Timing Banner ─────────────────────────────────
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.symmetric(
                      vertical: 4,
                      horizontal: 12,
                    ),
                    color: _primaryBlue,
                    child: pw.Text(
                      RxLocalizationService.translateTimingBanner(lang),
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        font: fontSemiBold,
                        fontSize: 8.5,
                        color: PdfColors.white,
                      ),
                    ),
                  ),

                  // ── 2. Header (Logo + ILAR Clinic + Prescribing Doctor) ──
                  pw.Padding(
                    padding: const pw.EdgeInsets.all(20),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        if (logoImage != null)
                          pw.Image(
                            logoImage,
                            width: 58,
                            height: 58,
                            fit: pw.BoxFit.contain,
                          )
                        else
                          pw.Container(
                            width: 54,
                            height: 54,
                            decoration: pw.BoxDecoration(
                              color: _softBlueBg,
                              borderRadius: pw.BorderRadius.circular(27),
                            ),
                            alignment: pw.Alignment.center,
                            child: pw.Text(
                              'ILAR',
                              style: pw.TextStyle(
                                font: fontBold,
                                fontSize: 12,
                                color: _primaryBlue,
                              ),
                            ),
                          ),
                        pw.SizedBox(width: 10),
                        pw.Expanded(
                          flex: 12,
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                'ILAR CLINIC',
                                style: pw.TextStyle(
                                  font: fontBold,
                                  fontSize: 20,
                                  color: _primaryBlue,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              pw.SizedBox(height: 1),
                              pw.Text(
                                'Reg. No. CHEN ALL 2020018492',
                                style: pw.TextStyle(
                                  font: fontRegular,
                                  fontSize: 9.5,
                                  color: _textSubtle,
                                ),
                              ),
                              pw.Text(
                                RxLocalizationService.translateClinicTagline(
                                  lang,
                                ),
                                style: pw.TextStyle(
                                  font: fontSemiBold,
                                  fontSize: 9,
                                  color: _amberText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(width: 10),
                        pw.Expanded(
                          flex: 11,
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.end,
                            children: [
                              pw.Text(
                                rx.doctorName.toUpperCase(),
                                textAlign: pw.TextAlign.right,
                                style: pw.TextStyle(
                                  font: fontBold,
                                  fontSize: 13,
                                  color: _primaryBlue,
                                ),
                              ),
                              if (rx.doctorQualifications.isNotEmpty)
                                pw.Text(
                                  rx.doctorQualifications,
                                  textAlign: pw.TextAlign.right,
                                  style: pw.TextStyle(
                                    font: fontSemiBold,
                                    fontSize: 9.5,
                                    color: _textMuted,
                                  ),
                                ),
                              pw.Text(
                                rx.doctorSpecialty,
                                textAlign: pw.TextAlign.right,
                                style: pw.TextStyle(
                                  font: fontRegular,
                                  fontSize: 9,
                                  color: _textSubtle,
                                ),
                              ),
                              if (rx.doctorRegNo.isNotEmpty)
                                pw.Text(
                                  'Reg: ${rx.doctorRegNo}',
                                  textAlign: pw.TextAlign.right,
                                  style: pw.TextStyle(
                                    font: fontRegular,
                                    fontSize: 9,
                                    color: _textLight,
                                  ),
                                ),
                              pw.Text(
                                '${RxLocalizationService.translateAppointmentPrefix(lang)} ${isOrtho ? '99999 99999' : '95660 24185'}',
                                textAlign: pw.TextAlign.right,
                                style: pw.TextStyle(
                                  font: fontBold,
                                  fontSize: 9,
                                  color: _textDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ── 3. Second Timing Strip ───────────────────────────────
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.symmetric(
                      vertical: 5,
                      horizontal: 16,
                    ),
                    color: _primaryBlue,
                    child: pw.Text(
                      RxLocalizationService.translateTimingBanner(lang),
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        font: fontSemiBold,
                        fontSize: 9.5,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                ],

                // ── 4. Patient Banner, Vitals & Clinical Body ──────────────
                pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: buildClinicalBody(),
                  ),
                ),

                pw.Spacer(),
                pw.SizedBox(height: 24),

                if (isRamprasath)
                  _buildRamprasathPdfFooter(
                    fontBold: fontBold,
                  )
                else ...[
                  // ── 11. Bottom Address Bar ───────────────────────────────
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 16,
                    ),
                    color: _primaryBlue,
                    child: pw.Text(
                      '106, 105/1, BB Rd, opp. Aavin Parlour, Chinnaiyan Colony, Perambur, Chennai 600011 • Appointment: 95660 24185',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        font: fontRegular,
                        fontSize: 8.5,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildRamprasathPdfHeader({
    required pw.MemoryImage? logoImage,
    required pw.Font fontBold,
    required pw.Font fontSemiBold,
    required pw.Font fontItalic,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.fromLTRB(20, 18, 20, 8),
      child: pw.Column(
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (logoImage != null)
                pw.Image(
                  logoImage,
                  width: 60,
                  height: 60,
                  fit: pw.BoxFit.contain,
                )
              else
                pw.Container(
                  width: 56,
                  height: 56,
                  decoration: pw.BoxDecoration(
                    color: _softBlueBg,
                    borderRadius: pw.BorderRadius.circular(28),
                  ),
                  alignment: pw.Alignment.center,
                  child: pw.Text(
                    'ILAR',
                    style: pw.TextStyle(
                      font: fontBold,
                      fontSize: 12,
                      color: _primaryBlue,
                    ),
                  ),
                ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                flex: 11,
                child: pw.Text(
                  'ILAR CLINIC',
                  style: pw.TextStyle(
                    font: fontBold,
                    fontSize: 22,
                    color: _primaryBlue,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Expanded(
                flex: 12,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Prof. Dr. D.R.RAMPRASATH',
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: 12.5,
                        color: _ramprasathPurple,
                      ),
                    ),
                    pw.Text(
                      'MS Ortho., D.Ortho',
                      style: pw.TextStyle(
                        font: fontSemiBold,
                        fontSize: 9.5,
                        color: _ramprasathPurple,
                      ),
                    ),
                    pw.Text(
                      'Specialised in\nComplex trauma, Arthroplasty,\nDeformity Correction, Spine & Paediatrics',
                      style: pw.TextStyle(
                        font: fontItalic,
                        fontSize: 8.8,
                        color: _ramprasathPurple,
                        lineSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Container(height: 2, color: _ramprasathPurple),
          pw.SizedBox(height: 2),
          pw.Container(height: 1, color: _ramprasathPurple),
        ],
      ),
    );
  }

  static pw.Widget _buildRamprasathPdfFooter({
    required pw.Font fontBold,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: pw.Column(
        children: [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 10),
            color: _ramprasathGreenBar,
            child: pw.Text(
              'CHIEF ORTHOPAEDIC SURGEON - GOVT. STANLEY HOSPITAL, CHENNAI',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                font: fontBold,
                fontSize: 8.5,
                color: PdfColors.white,
              ),
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 10),
            color: _ramprasathPurpleBar,
            child: pw.Text(
              'CONSULTANT : GKM HOSPITAL, NOBLE HOSPITAL, VS HOSPITAL',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                font: fontBold,
                fontSize: 8.5,
                color: PdfColors.white,
              ),
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 12),
            color: _primaryBlue,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'X-RAY FACILITY AVAILABLE',
                  style: pw.TextStyle(
                    font: fontBold,
                    fontSize: 8,
                    color: PdfColors.white,
                  ),
                ),
                pw.Text(
                  'TIMING : 6.00 pm to 9.00 pm',
                  style: pw.TextStyle(
                    font: fontBold,
                    fontSize: 8,
                    color: PdfColors.white,
                  ),
                ),
                pw.Text(
                  'Appointment : +91 95660 24185',
                  style: pw.TextStyle(
                    font: fontBold,
                    fontSize: 8,
                    color: PdfColors.white,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 5),
          pw.Text(
            'Old No. 105/1, New No.106, B.B. Main Road, Perambur, Chennai - 600011',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              font: fontBold,
              fontSize: 8.8,
              color: _primaryBlue,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _tableHeader(String text, pw.Font font) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          font: font,
          fontSize: 10.5,
          color: _textSubtle,
        ),
      ),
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

  /// Generates the A4 prescription PDF and opens the native Print dialog.
  /// Defaults to [RxPrintMode.preprintedPaperBodyOnly] so only the clinical
  /// body prints inside the blank space of pre-printed clinic stationery.
  static Future<void> printPrescriptionPdf({
    required PrescriptionRx rx,
    String languageCode = 'en',
    RxPrintMode printMode = RxPrintMode.preprintedPaperBodyOnly,
  }) async {
    final bytes = await generatePdfBytes(
      rx: rx,
      languageCode: languageCode,
      printMode: printMode,
    );
    final safeName = rx.patientName.trim().replaceAll(RegExp(r'\s+'), '_');
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: 'ILAR_Rx_${safeName.isEmpty ? rx.id : safeName}_${rx.date}',
    );
  }
}
