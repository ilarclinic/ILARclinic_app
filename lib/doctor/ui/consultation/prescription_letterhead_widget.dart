import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/services/rx_localization_service.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../data/models/prescription_rx.dart';

/// Reusable Authentic ILAR Clinic Letterhead Widget for any PrescriptionRx.
/// Supports dynamic localization (Tamil, Hindi, Telugu, English) while strictly
/// keeping medicine brand names and numbers untouched.
class PrescriptionLetterheadWidget extends StatelessWidget {
  final PrescriptionRx rx;
  final bool showShadow;
  final String languageCode;

  const PrescriptionLetterheadWidget({
    super.key,
    required this.rx,
    this.showShadow = true,
    this.languageCode = 'en',
  });

  static bool isRamprasathRx(PrescriptionRx rx) {
    final id = rx.doctorId.toLowerCase();
    final name = rx.doctorName.toLowerCase();
    final spec = rx.doctorSpecialty.toLowerCase();
    return id.contains('ramprasath') ||
        name.contains('ramprasath') ||
        spec.contains('ortho');
  }

  @override
  Widget build(BuildContext context) {
    final isOrtho = rx.doctorSpecialty.toLowerCase().contains('ortho');
    final isRamprasath = isRamprasathRx(rx);
    final lang = languageCode;

    return Container(
      width: 595,
      constraints: const BoxConstraints(
        minWidth: 595,
        maxWidth: 595,
        minHeight: 842, // Strict ISO 216 A4 Height (595 x 842 pt)
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1),
        boxShadow: showShadow
            ? const [
                BoxShadow(
                  color: Color(0x290F172A),
                  blurRadius: 24,
                  offset: Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: IntrinsicHeight(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isRamprasath)
                _buildRamprasathHeader()
              else ...[
                // ── 1. Top Timing Banner (Physical clinic card replica) ───────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
                  color: const Color(0xFF034DA2),
                  child: Text(
                    RxLocalizationService.translateTimingBanner(lang),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),

                // ── Header (Logo + ILAR Clinic + Doctor Info) ─────────────────────
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Logo
                      Image.asset(
                        'assets/logo/ilar_clinic_logo_png_192x192.png',
                        width: 58,
                        height: 58,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(27),
                          ),
                          child: const Icon(
                            Icons.local_hospital,
                            color: Color(0xFF034DA2),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Clinic Brand Title
                      Expanded(
                        flex: 12,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ILAR CLINIC',
                              style: GoogleFonts.inter(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF034DA2),
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Reg. No. CHEN ALL 2020018492',
                              style: GoogleFonts.inter(
                                fontSize: 9.5,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                            Text(
                              RxLocalizationService.translateClinicTagline(lang),
                              style: GoogleFonts.inter(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFB45309),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Doctor Credentials (Right side)
                      Expanded(
                        flex: 11,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              rx.doctorName.toUpperCase(),
                              textAlign: TextAlign.right,
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF034DA2),
                              ),
                            ),
                            if (rx.doctorQualifications.isNotEmpty)
                              Text(
                                rx.doctorQualifications,
                                textAlign: TextAlign.right,
                                style: GoogleFonts.inter(
                                  fontSize: 9.5,
                                  color: const Color(0xFF475569),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            Text(
                              rx.doctorSpecialty,
                              textAlign: TextAlign.right,
                              style: GoogleFonts.inter(
                                fontSize: 9,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                            if (rx.doctorRegNo.isNotEmpty)
                              Text(
                                'Reg: ${rx.doctorRegNo}',
                                textAlign: TextAlign.right,
                                style: GoogleFonts.inter(
                                  fontSize: 9,
                                  color: const Color(0xFF94A3B8),
                                ),
                              ),
                            Text(
                              '${RxLocalizationService.translateAppointmentPrefix(lang)} ${isOrtho ? '99999 99999' : '95660 24185'}',
                              textAlign: TextAlign.right,
                              style: GoogleFonts.inter(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Timing Strip ──────────────────────────────────────────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 16),
                  color: const Color(0xFF034DA2),
                  child: Text(
                    RxLocalizationService.translateTimingBanner(lang),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],

              // ── Patient Banner & Vitals ───────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${rx.patientName} (${RxLocalizationService.translateAge(rx.patientAge, lang).isNotEmpty ? RxLocalizationService.translateAge(rx.patientAge, lang) : RxLocalizationService.translateAdultOrChild(true, lang)} / ${RxLocalizationService.translateGender(rx.patientGender, lang)})',
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          rx.date.isNotEmpty ? rx.date : 'Recorded',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: const Color(0xFF64748B),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),

                    // Vitals
                    Builder(
                      builder: (_) {
                        final vitalsParts = <String>[];
                        if (rx.bp != null && rx.bp!.trim().isNotEmpty) {
                          vitalsParts.add(
                              '${RxLocalizationService.translateVitalLabel("BP", lang)} ${rx.bp!.trim()} mmHg');
                        }
                        if (rx.pulse != null && rx.pulse!.trim().isNotEmpty) {
                          vitalsParts.add(
                              '${RxLocalizationService.translateVitalLabel("Pulse", lang)} ${rx.pulse!.trim()} bpm');
                        }
                        if (rx.spo2 != null && rx.spo2!.trim().isNotEmpty) {
                          vitalsParts.add(
                              '${RxLocalizationService.translateVitalLabel("SpO2", lang)} ${rx.spo2!.trim()}%');
                        }
                        if (rx.temperature != null &&
                            rx.temperature!.trim().isNotEmpty) {
                          vitalsParts.add(
                              '${RxLocalizationService.translateVitalLabel("Temp", lang)} ${rx.temperature!.trim()}°F');
                        }
                        if (rx.weight != null && rx.weight!.trim().isNotEmpty) {
                          vitalsParts.add(
                              '${RxLocalizationService.translateVitalLabel("Wt", lang)} ${rx.weight!.trim()} kg');
                        }

                        if (vitalsParts.isEmpty) return const SizedBox.shrink();

                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0, bottom: 12.0),
                          child: Text(
                            vitalsParts.join(' | '),
                            style: GoogleFonts.inter(
                              fontSize: 10.5,
                              color: const Color(0xFF475569),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        );
                      },
                    ),

                    // ── Examination & Clinical Findings Block ────────────────────
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          RxLocalizationService.translateSectionTitle(
                              'Examination & Clinical Findings', lang),
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF034DA2),
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (rx.chiefComplaints.trim().isNotEmpty) ...[
                          Text(
                            '${RxLocalizationService.translateClinicalLabel("Complaints:", lang)} ${rx.chiefComplaints.trim()}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        if (rx.diagnosis.trim().isNotEmpty) ...[
                          Text(
                            '${RxLocalizationService.translateClinicalLabel("Diagnosis:", lang)} ${rx.diagnosis.trim()}',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF034DA2),
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        if (rx.clinicalFindings != null &&
                            rx.clinicalFindings!.trim().isNotEmpty) ...[
                          Text(
                            '${RxLocalizationService.translateClinicalLabel("Findings:", lang)} ${rx.clinicalFindings!.trim()}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        if (rx.jointExamination != null &&
                            rx.jointExamination!.joint != null) ...[
                          Text(
                            '${RxLocalizationService.translateClinicalLabel("Joint:", lang)} ${rx.jointExamination!.joint}'
                            '${rx.jointExamination!.rangeOfMotion != null ? " · ${RxLocalizationService.translateClinicalLabel('ROM:', lang)} ${rx.jointExamination!.rangeOfMotion}" : ""}'
                            '${rx.jointExamination!.hasTenderness ? " · ${RxLocalizationService.translateClinicalLabel('Tenderness: Present', lang)}" : ""}'
                            '${rx.jointExamination!.hasSwelling ? " · ${RxLocalizationService.translateClinicalLabel('Swelling: Present', lang)}" : ""}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        if (rx.obstetricDetails != null &&
                            (rx.obstetricDetails!.lmp != null ||
                                rx.obstetricDetails!.edd != null ||
                                rx.obstetricDetails!.gestationalAge != null ||
                                rx.obstetricDetails!.gravida != null)) ...[
                          Text(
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
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        if (rx.medicalHistory != null &&
                            rx.medicalHistory!.trim().isNotEmpty) ...[
                          Text(
                            '${RxLocalizationService.translateClinicalLabel("Medical History:", lang)} ${rx.medicalHistory!.trim()}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        if (rx.surgicalHistory != null &&
                            rx.surgicalHistory!.trim().isNotEmpty) ...[
                          Text(
                            '${RxLocalizationService.translateClinicalLabel("Surgical History:", lang)} ${rx.surgicalHistory!.trim()}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        if (rx.familyHistory != null &&
                            rx.familyHistory!.trim().isNotEmpty) ...[
                          Text(
                            '${RxLocalizationService.translateClinicalLabel("Family History:", lang)} ${rx.familyHistory!.trim()}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        if (rx.menstrualHistory != null &&
                            rx.menstrualHistory!.trim().isNotEmpty) ...[
                          Text(
                            '${RxLocalizationService.translateClinicalLabel("Menstrual History:", lang)} ${rx.menstrualHistory!.trim()}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        if (rx.obstetricHistory != null &&
                            rx.obstetricHistory!.trim().isNotEmpty) ...[
                          Text(
                            '${RxLocalizationService.translateClinicalLabel("Obstetric History:", lang)} ${rx.obstetricHistory!.trim()}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        const SizedBox(height: 14),
                      ],
                    ),

                    // ── Rx Medications Table ──────────────────────────────────
                    if (rx.medicines.isNotEmpty) ...[
                      Text(
                        RxLocalizationService.translateSectionTitle(
                            '℞ Medications', lang),
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF034DA2),
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Table
                      Table(
                        columnWidths: const {
                          0: FlexColumnWidth(4.5),
                          1: FlexColumnWidth(1.8),
                          2: FlexColumnWidth(2.5),
                          3: FlexColumnWidth(1.2),
                        },
                        children: [
                          TableRow(
                            decoration: const BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                            ),
                            children: [
                              _buildTableHeader(
                                  RxLocalizationService.translateTableHeader(
                                      'Medicine', lang)),
                              _buildTableHeader(
                                  RxLocalizationService.translateTableHeader(
                                      'Dose', lang)),
                              _buildTableHeader(
                                  RxLocalizationService.translateTableHeader(
                                      'Timing', lang)),
                              _buildTableHeader(
                                  RxLocalizationService.translateTableHeader(
                                      'Days', lang)),
                            ],
                          ),
                          ...rx.medicines.map((m) {
                            return TableRow(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6.0,
                                  ),
                                  child: Text(
                                    // Form is translated; Brand name and Strength remain authentic English/Latin!
                                    '${RxLocalizationService.translateForm(m.form, lang)} ${m.brandName} ${m.strength}',
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF1E293B),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6.0,
                                  ),
                                  child: Text(
                                    // Numbers e.g. 1-0-1 stay numeric; words e.g. Once daily get translated
                                    RxLocalizationService.translateFrequency(
                                        m.frequency, lang),
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: const Color(0xFF475569),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6.0,
                                  ),
                                  child: Text(
                                    RxLocalizationService.translateTiming(
                                        m.timing, lang),
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: const Color(0xFF475569),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6.0,
                                  ),
                                  child: Text(
                                    // Pure numbers preserved
                                    m.duration.replaceAll(RegExp(r'[^0-9]'), ''),
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: const Color(0xFF475569),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Surgical / Procedure Advised
                    if (rx.procedureAdvised != null &&
                        rx.procedureAdvised!.trim().isNotEmpty) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.medical_services_outlined,
                                  size: 14,
                                  color: Color(0xFFDC2626),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  RxLocalizationService.translateSectionTitle(
                                      'Procedure Advised:', lang),
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFFDC2626),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    rx.procedureAdvised!.trim(),
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF991B1B),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (rx.procedureTentativeDate != null) ...[
                              const SizedBox(height: 3),
                              Text(
                                '${RxLocalizationService.translateTentativeDate(lang)} ${rx.procedureTentativeDate!.day}/${rx.procedureTentativeDate!.month}/${rx.procedureTentativeDate!.year}',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF7F1D1D),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Investigations Advised
                    if (rx.investigationsAdvised.isNotEmpty) ...[
                      Text(
                        RxLocalizationService.translateSectionTitle(
                            'Investigations Advised', lang),
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF034DA2),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rx.investigationsAdvised
                            .map((inv) => RxLocalizationService
                                .translateInvestigation(inv, lang))
                            .join(', '),
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1E293B),
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Advice / Diet Instructions
                    if (rx.dietInstructions != null &&
                        rx.dietInstructions!.trim().isNotEmpty) ...[
                      Text(
                        '${RxLocalizationService.translateSectionTitle("Advice:", lang)} ${RxLocalizationService.translateAdvice(rx.dietInstructions!.trim(), lang)}',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1E293B),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    // Follow-up Pill
                    if (rx.followUpDate != null &&
                        rx.followUpDate!.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          RxLocalizationService.translateFollowUp(
                              rx.followUpDate!, lang),
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF034DA2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ] else if (rx.followUpDays != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          RxLocalizationService.translateFollowUp(
                              'Review after ${rx.followUpDays} days', lang),
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF034DA2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),

              // ── Flexible Space to always maintain standard A4 proportions ─────
              const Spacer(),
              const SizedBox(height: 24),

              if (isRamprasath)
                _buildRamprasathFooter()
              else ...[
                // ── Bottom Address Bar (Always pinned to bottom of A4) ────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
                  color: const Color(0xFF034DA2),
                  child: Text(
                    '106, 105/1, BB Rd, opp. Aavin Parlour, Chinnaiyan Colony, Perambur, Chennai 600011 • Appointment: 95660 24185',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 8.5,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRamprasathHeader() {
    const purple = Color(0xFF6B3FA0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Image.asset(
                'assets/logo/ilar_clinic_logo_png_192x192.png',
                width: 60,
                height: 60,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: const Icon(
                    Icons.local_hospital,
                    color: Color(0xFF034DA2),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 11,
                child: Text(
                  'ILAR CLINIC',
                  style: GoogleFonts.inter(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF034DA2),
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Prof. Dr. D.R.RAMPRASATH',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: purple,
                      ),
                    ),
                    Text(
                      'MS Ortho., D.Ortho',
                      style: GoogleFonts.inter(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: purple,
                      ),
                    ),
                    Text(
                      'Specialised in\nComplex trauma, Arthroplasty,\nDeformity Correction, Spine & Paediatrics',
                      style: GoogleFonts.inter(
                        fontSize: 8.8,
                        fontWeight: FontWeight.w700,
                        fontStyle: FontStyle.italic,
                        color: purple,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(height: 2, color: purple),
          const SizedBox(height: 2),
          Container(height: 1, color: purple),
        ],
      ),
    );
  }

  Widget _buildRamprasathFooter() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 10),
            color: const Color(0xFF52B74A),
            child: Text(
              'CHIEF ORTHOPAEDIC SURGEON - GOVT. STANLEY HOSPITAL, CHENNAI',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 10),
            color: const Color(0xFF8561A8),
            child: Text(
              'CONSULTANT : GKM HOSPITAL, NOBLE HOSPITAL, VS HOSPITAL',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
            color: const Color(0xFF034DA2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'X-RAY FACILITY AVAILABLE',
                    style: GoogleFonts.inter(
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    'TIMING : 6.00 pm to 9.00 pm',
                    style: GoogleFonts.inter(
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    'Appointment : +91 95660 24185',
                    style: GoogleFonts.inter(
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Old No. 105/1, New No.106, B.B. Main Road, Perambur, Chennai - 600011',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 8.8,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF034DA2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 10.5,
          color: const Color(0xFF64748B),
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
