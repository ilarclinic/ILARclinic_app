import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/models/record_model.dart';
import '../../../core/providers/language_provider.dart';
import '../../../core/services/firestore_collections.dart';
import '../../../core/services/prescription_pdf_service.dart';
import '../../../doctor/data/models/prescription_rx.dart';
import '../../../doctor/ui/consultation/prescription_letterhead_widget.dart';

/// Full-screen patient prescription viewer rendering the authentic clinical
/// letterhead with dynamic multi-language translation (Tamil, English, Hindi, Telugu),
/// while strictly preserving medicine brand names and numbers.
class PrescriptionViewerScreen extends ConsumerStatefulWidget {
  final Prescription prescription;

  const PrescriptionViewerScreen({
    super.key,
    required this.prescription,
  });

  @override
  ConsumerState<PrescriptionViewerScreen> createState() =>
      _PrescriptionViewerScreenState();
}

class _PrescriptionViewerScreenState
    extends ConsumerState<PrescriptionViewerScreen> {
  PrescriptionRx? _loadedRx;
  bool _isLoading = false;
  late String _selectedLanguageCode;

  @override
  void initState() {
    super.initState();
    // Default to the patient's saved app preference
    _selectedLanguageCode = ref.read(languageProvider).code;
    _loadedRx = widget.prescription.rawRx;
    if (_loadedRx == null && widget.prescription.id.isNotEmpty) {
      _fetchFromFirestore();
    }
  }

  Future<void> _fetchFromFirestore() async {
    setState(() => _isLoading = true);
    try {
      final doc = await FirebaseFirestore.instance
          .collection(FirestoreCollections.prescriptions)
          .doc(widget.prescription.id)
          .get();
      if (doc.exists && doc.data() != null && mounted) {
        setState(() {
          _loadedRx = PrescriptionRx.fromJson(doc.data()!);
          _isLoading = false;
        });
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _sharePrescription(BuildContext context) async {
    final rx = _loadedRx ?? widget.prescription.rawRx;
    if (rx == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Prescription details not available to share.')),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Preparing official prescription PDF...'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );

    try {
      await PrescriptionPdfService.sharePrescriptionPdf(
        rx: rx,
        languageCode: _selectedLanguageCode,
      );
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Could not share PDF: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showLanguagePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Prescription Language',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Select a language to instantly translate clinical directions while keeping medicine names intact.',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 14),
              for (final lang in supportedLanguages)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    lang.displayName,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: _selectedLanguageCode == lang.code
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: _selectedLanguageCode == lang.code
                          ? const Color(0xFF034DA2)
                          : const Color(0xFF1E293B),
                    ),
                  ),
                  trailing: _selectedLanguageCode == lang.code
                      ? const Icon(Icons.check_circle_rounded,
                          color: Color(0xFF034DA2))
                      : const Icon(Icons.circle_outlined,
                          color: Color(0xFFCBD5E1)),
                  onTap: () {
                    setState(() => _selectedLanguageCode = lang.code);
                    Navigator.of(ctx).pop();
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFF0F172A),
        body: Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }

    final effectiveRx = _loadedRx ??
        widget.prescription.rawRx ??
        PrescriptionRx(
          id: widget.prescription.id,
          visitId: widget.prescription.bookingRef ?? '',
          patientId: '',
          patientName: widget.prescription.patientName ?? 'Patient',
          patientPhone: '',
          patientAge: widget.prescription.patientAge != null
              ? '${widget.prescription.patientAge} yrs'
              : '',
          patientGender: widget.prescription.patientGender ?? '',
          doctorId: widget.prescription.doctorName.toLowerCase().contains('anuradha')
              ? 'anuradha'
              : 'ramprasath',
          doctorName: widget.prescription.doctorName,
          doctorSpecialty: widget.prescription.specialty,
          doctorQualifications: widget.prescription.doctorName
                  .toLowerCase()
                  .contains('anuradha')
              ? 'DGO, DNB(OG), DRM (Germany)'
              : 'MS (Ortho), FASM, FIAS',
          doctorRegNo: 'Reg. No. CHEN ALL 20200018492',
          date: DateFormat('yyyy-MM-dd').format(widget.prescription.issuedAt),
          createdAt: widget.prescription.issuedAt,
          updatedAt: widget.prescription.issuedAt,
          status: PrescriptionStatus.sent,
          diagnosis: widget.prescription.diagnosis,
          chiefComplaints: '',
          medicines: const [],
        );

    final currentLangOption = supportedLanguages
            .where((l) => l.code == _selectedLanguageCode)
            .firstOrNull ??
        supportedLanguages.first;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A), // Dark slate backdrop for clean paper contrast
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: Colors.white, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Prescription Details',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            Text(
              effectiveRx.id,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                color: Colors.white70,
              ),
            ),
          ],
        ),
        actions: [
          // Language Switcher Button in AppBar
          TextButton.icon(
            onPressed: _showLanguagePicker,
            icon: const Icon(Icons.translate_rounded,
                color: Color(0xFF38BDF8), size: 16),
            label: Text(
              currentLangOption.name,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            style: TextButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.1),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          const SizedBox(width: 4),

          // Share Button
          IconButton(
            tooltip: 'Share Prescription',
            icon: const Icon(Icons.share_outlined,
                color: Colors.white, size: 20),
            onPressed: () => _sharePrescription(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // ── Fast Language Switcher Chip Row ──────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: const Color(0xFF1E293B),
            child: Row(
              children: [
                const Icon(Icons.g_translate_rounded,
                    size: 15, color: Color(0xFF94A3B8)),
                const SizedBox(width: 8),
                Text(
                  'Rx Language:',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: supportedLanguages.take(5).map((lang) {
                        final isSel = _selectedLanguageCode == lang.code;
                        return GestureDetector(
                          onTap: () =>
                              setState(() => _selectedLanguageCode = lang.code),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: isSel
                                  ? const Color(0xFF034DA2)
                                  : Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSel
                                    ? const Color(0xFF38BDF8)
                                    : Colors.white24,
                              ),
                            ),
                            child: Text(
                              lang.code == 'en' ? 'English' : lang.nativeName,
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight:
                                    isSel ? FontWeight.w700 : FontWeight.w500,
                                color: isSel ? Colors.white : Colors.white70,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── A4 Interactive Letterhead Canvas ─────────────────────────────
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return InteractiveViewer(
                  maxScale: 4.0,
                  minScale: 0.5,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 16),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: 595,
                          child: PrescriptionLetterheadWidget(
                            rx: effectiveRx,
                            showShadow: true,
                            languageCode: _selectedLanguageCode,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
