import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../shared/widgets/center_loading_overlay.dart';
import '../../../core/services/clinic_notification_service.dart';
import '../../../core/services/firestore_collections.dart';
import '../../../core/services/prescription_pdf_service.dart';
import '../../../receptionist/data/models/bill_rx.dart';
import '../../../receptionist/data/models/patient_rx.dart';
import '../../../receptionist/providers/receptionist_providers.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../data/models/prescription_rx.dart';
import '../../providers/doctor_providers.dart';
import '../../providers/doctor_session_provider.dart';
import '../../providers/patient_bills_provider.dart';
import '../../services/doctor_billing_service.dart';
import '../billing/doctor_bill_card.dart';
import '../billing/doctor_bill_creator_sheet.dart';
import '../consultation/prescription_letterhead_widget.dart';

class DoctorPatientDetailScreen extends ConsumerStatefulWidget {
  final String patientId;
  final int initialTabIndex;

  const DoctorPatientDetailScreen({
    super.key,
    required this.patientId,
    this.initialTabIndex = 0,
  });

  @override
  ConsumerState<DoctorPatientDetailScreen> createState() =>
      _DoctorPatientDetailScreenState();
}

class _DoctorPatientDetailScreenState
    extends ConsumerState<DoctorPatientDetailScreen> {
  late int _selectedTab;
  bool _onlyMyBills = true;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTabIndex > 1 ? 1 : widget.initialTabIndex;
  }

  Future<void> _showEditClinicalInfoDialog(PatientRx patient) async {
    String selectedBloodGroup = patient.bloodGroup ?? 'O+';
    final allergiesCtrl = TextEditingController(text: patient.allergies ?? '');

    const bloodGroups = [
      'A+',
      'A-',
      'B+',
      'B-',
      'O+',
      'O-',
      'AB+',
      'AB-',
      'Not Known',
    ];
    if (!bloodGroups.contains(selectedBloodGroup)) {
      selectedBloodGroup = 'O+';
    }

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Edit Clinical Info',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: RxTokens.textDark,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Blood Group',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: RxTokens.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: selectedBloodGroup,
                      items: bloodGroups
                          .map(
                            (bg) =>
                                DropdownMenuItem(value: bg, child: Text(bg)),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedBloodGroup = val);
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Allergies & Contraindications',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: RxTokens.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: allergiesCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'e.g. Penicillin, NSAIDs, Sulfa, Dust, or NKDA',
                    hintStyle: GoogleFonts.inter(
                      fontSize: 13,
                      color: RxTokens.textMuted,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(color: RxTokens.textMuted),
              ),
            ),
            RxPrimaryButton(
              label: 'Save',
              height: 38,
              onPressed: () async {
                final scaffold = ScaffoldMessenger.of(context);
                final patientName = patient.name;
                Navigator.of(ctx).pop();
                final updated = patient.copyWith(
                  bloodGroup: selectedBloodGroup,
                  allergies: allergiesCtrl.text.trim().isEmpty
                      ? 'None'
                      : allergiesCtrl.text.trim(),
                );
                await ref.read(patientsRepositoryProvider).upsert(updated);

                // Also persist directly to /patients in Firestore
                try {
                  await FirebaseFirestore.instance
                      .collection(FirestoreCollections.patients)
                      .doc(patient.id)
                      .set({
                        'bloodGroup': selectedBloodGroup,
                        'allergies': allergiesCtrl.text.trim().isEmpty
                            ? 'None'
                            : allergiesCtrl.text.trim(),
                        'updatedAt': FieldValue.serverTimestamp(),
                      }, SetOptions(merge: true));
                } catch (_) {}

                if (mounted) {
                  scaffold.showSnackBar(
                    SnackBar(
                      content: Text(
                        'Clinical information updated for $patientName',
                      ),
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleUnsendPrescription(PrescriptionRx rx) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.undo_rounded, color: Color(0xFFD97706)),
            const SizedBox(width: 8),
            Text(
              'Undo Send Prescription?',
              style: GoogleFonts.inter(
                fontSize: 16.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          'This will retract the prescription. It will be immediately hidden from the patient app until you send it again.',
          style: GoogleFonts.inter(
            fontSize: 13.5,
            color: const Color(0xFF475569),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD97706),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Retract Rx'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await CenterLoadingOverlay.run(
        context,
        () => ref.read(prescriptionsRepositoryProvider).unsendPrescription(rx.id),
        message: 'Updating prescription...',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Prescription retracted. Hidden from patient until re-sent.',
            ),
            backgroundColor: Color(0xFFD97706),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _handleSendPrescription(
    PrescriptionRx rx,
    PatientRx patient,
  ) async {
    await CenterLoadingOverlay.run(
      context,
      () async {
        await ref.read(prescriptionsRepositoryProvider).sendToPatient(rx.id);

        try {
          await ClinicNotificationService.onRxIssued(
            prescriptionId: rx.id,
            visitId: rx.visitId,
            patientName: patient.name,
            patientPhone: patient.phone,
            doctorId: rx.doctorId,
            doctorName: rx.doctorName,
            notifyPatient: true,
            includeBillingNotification: false,
          );
        } catch (e) {
          debugPrint('Send Rx notification notice: $e');
        }
      },
      message: 'Sending prescription...',
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Prescription sent to ${patient.name} in the patient app.',
        ),
        backgroundColor: const Color(0xFF15803D),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showPrescriptionViewer(PrescriptionRx rx) {
    String viewerLang = 'en';

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720, maxHeight: 880),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFD4DBE4),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Top control bar
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.description_outlined,
                              size: 18,
                              color: Color(0xFF034DA2),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Prescription · ${rx.date}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.print_outlined,
                                color: Color(0xFF034DA2),
                              ),
                              onPressed: () =>
                                  PrescriptionPdfService.printPrescriptionPdf(
                                rx: rx,
                                languageCode: viewerLang,
                              ),
                              tooltip: 'Print Rx',
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.share_outlined,
                                color: Color(0xFF034DA2),
                              ),
                              onPressed: () =>
                                  PrescriptionPdfService.sharePrescriptionPdf(
                                rx: rx,
                                languageCode: viewerLang,
                              ),
                              tooltip: 'Share PDF',
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.close_rounded,
                                color: Color(0xFF475569),
                              ),
                              onPressed: () => Navigator.of(context).pop(),
                              tooltip: 'Close',
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final lang in [
                                  const {'code': 'en', 'label': 'EN'},
                                  const {'code': 'ta', 'label': 'தமிழ்'},
                                  const {'code': 'hi', 'label': 'हिन्दी'},
                                  const {'code': 'ml', 'label': 'മലയാളം'},
                                  const {'code': 'te', 'label': 'తెలుగు'},
                                  const {'code': 'kn', 'label': 'ಕನ್ನಡ'},
                                ])
                                  GestureDetector(
                                    onTap: () => setDialogState(
                                      () => viewerLang = lang['code']!,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: viewerLang == lang['code']
                                            ? const Color(0xFF034DA2)
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Text(
                                        lang['label']!,
                                        style: GoogleFonts.inter(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: viewerLang == lang['code']
                                              ? Colors.white
                                              : const Color(0xFF475569),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Authentic Live Letterhead Body
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: PrescriptionLetterheadWidget(
                        rx: rx,
                        languageCode: viewerLang,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allPatients = ref.watch(patientsStreamProvider).value ?? [];
    final allPrescriptions = ref.watch(prescriptionsStreamProvider).value ?? [];
    final doctor = ref.watch(doctorSessionProvider);
    final isDesktop = RxBreakpoints.isDesktop(context);

    final cleanDigits = widget.patientId.replaceAll(RegExp(r'[^0-9]'), '');
    final last10 = cleanDigits.length >= 10
        ? cleanDigits.substring(cleanDigits.length - 10)
        : cleanDigits;

    final patient = allPatients.where((p) {
      if (p.id == widget.patientId) return true;
      if (last10.isNotEmpty) {
        final pPhone = p.phone.replaceAll(RegExp(r'[^0-9]'), '');
        if (pPhone.contains(last10)) return true;
      }
      return false;
    }).firstOrNull;

    final patientPrescriptions = allPrescriptions.where((p) {
      if (p.patientId == widget.patientId) return true;
      if (patient != null && p.patientId == patient.id) return true;
      if (last10.isNotEmpty) {
        final rxPhone = p.patientPhone.replaceAll(RegExp(r'[^0-9]'), '');
        if (rxPhone.contains(last10)) return true;
      }
      if (patient != null && patient.phone.isNotEmpty) {
        final pPhone = patient.phone.replaceAll(RegExp(r'[^0-9]'), '');
        final rxPhone = p.patientPhone.replaceAll(RegExp(r'[^0-9]'), '');
        if (rxPhone.isNotEmpty &&
            (rxPhone == pPhone ||
                rxPhone.contains(pPhone) ||
                pPhone.contains(rxPhone))) {
          return true;
        }
      }
      return false;
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (patient == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Patient Details')),
        body: const Center(child: Text('Patient not found')),
      );
    }

    final allBills = ref.watch(billsStreamProvider).valueOrNull ?? [];
    final providerBills = ref.watch(patientBillsProvider(patient.id));

    // Combine provider results with direct phone/id matching to ensure 100% visibility
    final combinedBills = <String, BillRx>{};
    for (final b in providerBills) {
      combinedBills[b.id] = b;
    }
    final pPhoneDigits = patient.phone.replaceAll(RegExp(r'[^0-9]'), '');
    final pPhone10 = pPhoneDigits.length >= 10
        ? pPhoneDigits.substring(pPhoneDigits.length - 10)
        : pPhoneDigits;

    for (final b in allBills) {
      if (b.patientId == patient.id || b.patientId == widget.patientId) {
        combinedBills[b.id] = b;
        continue;
      }
      if (pPhone10.isNotEmpty) {
        final bPhoneDigits = b.patientPhone.replaceAll(RegExp(r'[^0-9]'), '');
        final bPhone10 = bPhoneDigits.length >= 10
            ? bPhoneDigits.substring(bPhoneDigits.length - 10)
            : bPhoneDigits;
        final bPidDigits = b.patientId.replaceAll(RegExp(r'[^0-9]'), '');
        final bPid10 = bPidDigits.length >= 10
            ? bPidDigits.substring(bPidDigits.length - 10)
            : bPidDigits;
        if (bPhone10 == pPhone10 ||
            bPhoneDigits.contains(pPhone10) ||
            bPid10 == pPhone10) {
          combinedBills[b.id] = b;
          continue;
        }
      }
      if (b.patientName.trim().isNotEmpty &&
          b.patientName.trim().toLowerCase() ==
              patient.name.trim().toLowerCase()) {
        combinedBills[b.id] = b;
      }
    }
    final patientBills = combinedBills.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Scaffold(
      backgroundColor: RxTokens.canvasBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: RxTokens.textDark),
          onPressed: () => context.pop(),
        ),
        title: Text(
          patient.name,
          style: GoogleFonts.inter(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: RxPrimaryButton(
              label: 'New Rx',
              icon: Icons.edit_note_rounded,
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              onPressed: () {
                // Creates walk-in visit or finds open visit
                context.push('/doctor/patients?newRx=${patient.id}');
              },
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: isDesktop ? 36 : 16,
          vertical: isDesktop ? 24 : 16,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Patient Banner Card ─────────────────────────────────────
                RxCard(
                  padding: EdgeInsets.all(isDesktop ? 24 : 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: isDesktop ? 26 : 22,
                            backgroundColor: RxTokens.softBluePill,
                            child: Text(
                              patient.name.isNotEmpty
                                  ? patient.name[0].toUpperCase()
                                  : 'P',
                              style: GoogleFonts.inter(
                                fontSize: isDesktop ? 20 : 18,
                                fontWeight: FontWeight.bold,
                                color: RxTokens.primaryBlue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  patient.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: isDesktop ? 18 : 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: RxTokens.textDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Builder(
                                  builder: (context) {
                                    final parts = <String>[];
                                    if (patient.ageLabel.trim().isNotEmpty) {
                                      parts.add(patient.ageLabel.trim());
                                    }
                                    final g = patient.gender.name;
                                    if (g.isNotEmpty) {
                                      parts.add(
                                        '${g[0].toUpperCase()}${g.substring(1)}',
                                      );
                                    }
                                    final p = RxFormatters.formatPhone(
                                      patient.phone,
                                    ).trim();
                                    if (p.isNotEmpty) {
                                      parts.add(p);
                                    }
                                    return Text(
                                      parts.join(' · '),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        color: RxTokens.textMuted,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFBFDBFE),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.water_drop_outlined,
                                  size: 14,
                                  color: RxTokens.primaryBlue,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Blood: ${patient.bloodGroup?.isNotEmpty == true ? patient.bloodGroup! : 'Not set'}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: RxTokens.primaryBlue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: const Color(0xFFFECACA),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 14,
                                  color: Color(0xFFDC2626),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Allergies: ${patient.allergies?.isNotEmpty == true ? patient.allergies! : 'None / NKDA'}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFFDC2626),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          InkWell(
                            onTap: () => _showEditClinicalInfoDialog(patient),
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: RxTokens.cardBg,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: RxTokens.borderLight,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.edit_outlined,
                                    size: 13,
                                    color: RxTokens.primaryBlue,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Edit Info',
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: RxTokens.primaryBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // ── Tab Navigation (Old Rx | Bills) ──────────────────────────
                Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildTabPill(
                      'Old Prescriptions (${patientPrescriptions.length})',
                      0,
                    ),
                    _buildTabPill('Bills (${patientBills.length})', 1),
                    if (_selectedTab == 1)
                      ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: RxTokens.primaryBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(
                            Icons.receipt_long_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          label: Text(
                            'Create Bill',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: () =>
                              DoctorBillCreatorSheet.show(context, patient),
                        ),
                  ],
                ),
                const SizedBox(height: 16),

                // ── Tab 0: Old Prescriptions ─────────────────────────────────
                if (_selectedTab == 0) ...[
                  if (patientPrescriptions.isEmpty)
                    _buildEmptyTab(
                      'No prescriptions yet',
                      'Prescriptions written by doctors will appear here.',
                    )
                  else
                    ...patientPrescriptions.map((rx) {
                      final isAuthor = rx.doctorId == doctor.id;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: RxTokens.cardShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    rx.date,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: RxTokens.textDark,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                RxStatusBadge(
                                  label: rx.isSent ? 'SENT' : 'SAVED',
                                  bgColor: rx.isSent
                                      ? const Color(0xFFDCFCE7)
                                      : const Color(0xFFFEF3C7),
                                  textColor: rx.isSent
                                      ? const Color(0xFF15803D)
                                      : const Color(0xFFB45309),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Doctor: ${rx.doctorName} (${rx.doctorSpecialty})',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                color: RxTokens.textMuted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Diagnosis: ${rx.diagnosis}',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: RxTokens.textDark,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: RxTokens.inputFill,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.visibility_outlined,
                                    size: 16,
                                    color: RxTokens.textDark,
                                  ),
                                  label: Text(
                                    'View',
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      color: RxTokens.textDark,
                                    ),
                                  ),
                                  onPressed: () => _showPrescriptionViewer(rx),
                                ),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFEFF6FF),
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.picture_as_pdf_outlined,
                                    size: 16,
                                    color: RxTokens.primaryBlue,
                                  ),
                                  label: Text(
                                    'Share PDF',
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: RxTokens.primaryBlue,
                                    ),
                                  ),
                                  onPressed: () =>
                                      PrescriptionPdfService.sharePrescriptionPdf(
                                    rx: rx,
                                    languageCode: 'en',
                                  ),
                                ),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFF0FDF4),
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.print_outlined,
                                    size: 16,
                                    color: Color(0xFF15803D),
                                  ),
                                  label: Text(
                                    'Print',
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF15803D),
                                    ),
                                  ),
                                  onPressed: () =>
                                      PrescriptionPdfService.printPrescriptionPdf(
                                    rx: rx,
                                    languageCode: 'en',
                                  ),
                                ),
                                if (isAuthor) ...[
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: RxTokens.inputFill,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 16,
                                      color: RxTokens.textDark,
                                    ),
                                    label: Text(
                                      'Edit',
                                      style: GoogleFonts.inter(
                                        fontSize: 12.5,
                                        color: RxTokens.textDark,
                                      ),
                                    ),
                                    onPressed: () => context.push(
                                      '/doctor/consultation/${rx.visitId}',
                                    ),
                                  ),
                                  if (!rx.isSent)
                                    RxPrimaryButton(
                                      label: 'Send to Patient',
                                      icon: Icons.send_rounded,
                                      height: 36,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      onPressed: () =>
                                          _handleSendPrescription(rx, patient),
                                    )
                                  else ...[
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(
                                          0xFFDCFCE7,
                                        ),
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                      onPressed: null,
                                      child: Text(
                                        'Sent ${rx.sentAt != null ? RxFormatters.formatDateShort(rx.sentAt!) : ''}',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: const Color(0xFF15803D),
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(
                                          0xFFFEF3C7,
                                        ),
                                        foregroundColor: const Color(
                                          0xFFB45309,
                                        ),
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.undo_rounded,
                                        size: 15,
                                        color: Color(0xFFB45309),
                                      ),
                                      label: Text(
                                        'Undo Send',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFFB45309),
                                        ),
                                      ),
                                      onPressed: () =>
                                          _handleUnsendPrescription(rx),
                                    ),
                                  ],
                                ],
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                ],

                // ── Tab 1: Bills ─────────────────────────────────────────────
                if (_selectedTab == 1) ...() {
                  final myBills = patientBills
                      .where(
                        (b) => DoctorBillingService.isBillOwnedByDoctor(
                          b,
                          doctor,
                        ),
                      )
                      .toList();
                  final visibleBills = _onlyMyBills ? myBills : patientBills;

                  return [
                    if (patientBills.isNotEmpty) ...[
                      Row(
                        children: [
                          ChoiceChip(
                            label: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('My Bills'),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _onlyMyBills
                                        ? RxTokens.primaryBlue
                                            .withValues(alpha: 0.14)
                                        : const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${myBills.length}',
                                    style: GoogleFonts.inter(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: _onlyMyBills
                                          ? RxTokens.primaryBlue
                                          : RxTokens.textSubtle,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            selected: _onlyMyBills,
                            selectedColor: const Color(0xFFEFF6FF),
                            backgroundColor: Colors.white,
                            showCheckmark: false,
                            labelStyle: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: _onlyMyBills
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: _onlyMyBills
                                  ? RxTokens.primaryBlue
                                  : RxTokens.textDark,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: _onlyMyBills
                                    ? RxTokens.primaryBlue
                                    : const Color(0xFFCBD5E1),
                              ),
                            ),
                            onSelected: (val) {
                              if (val && !_onlyMyBills) {
                                setState(() => _onlyMyBills = true);
                              }
                            },
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('All Bills'),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: !_onlyMyBills
                                        ? RxTokens.primaryBlue
                                            .withValues(alpha: 0.14)
                                        : const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${patientBills.length}',
                                    style: GoogleFonts.inter(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: !_onlyMyBills
                                          ? RxTokens.primaryBlue
                                          : RxTokens.textSubtle,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            selected: !_onlyMyBills,
                            selectedColor: const Color(0xFFEFF6FF),
                            backgroundColor: Colors.white,
                            showCheckmark: false,
                            labelStyle: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: !_onlyMyBills
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: !_onlyMyBills
                                  ? RxTokens.primaryBlue
                                  : RxTokens.textDark,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: !_onlyMyBills
                                    ? RxTokens.primaryBlue
                                    : const Color(0xFFCBD5E1),
                              ),
                            ),
                            onSelected: (val) {
                              if (val && _onlyMyBills) {
                                setState(() => _onlyMyBills = false);
                              }
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (visibleBills.isEmpty)
                      Column(
                        children: [
                          _buildEmptyTab(
                            _onlyMyBills && patientBills.isNotEmpty
                                ? 'No bills created by ${doctor.name}'
                                : 'No bills yet',
                            _onlyMyBills && patientBills.isNotEmpty
                                ? 'Switch to All Bills to view bills from other doctors (read-only).'
                                : 'Bills created for ${patient.name} will appear here.',
                          ),
                          if (_onlyMyBills && patientBills.isNotEmpty)
                            TextButton(
                              onPressed: () =>
                                  setState(() => _onlyMyBills = false),
                              child: const Text('View All Bills'),
                            ),
                        ],
                      )
                    else
                      ...() {
                        final rxBills = visibleBills
                            .where(
                              (b) =>
                                  b.billSource == 'rx_generated' ||
                                  b.prescriptionId != null,
                            )
                            .toList();
                        final manualBills = visibleBills
                            .where((b) => !rxBills.contains(b))
                            .toList();

                      return [
                        if (rxBills.isNotEmpty)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFDCFCE7),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Icon(
                                      Icons.receipt_long_rounded,
                                      size: 15,
                                      color: Color(0xFF16A34A),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Prescription & Consultation Bills (${rxBills.length})',
                                    style: GoogleFonts.inter(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF0F172A),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              ...rxBills.map(
                                (bill) => DoctorBillCard(bill: bill),
                              ),
                              const SizedBox(height: 14),
                            ],
                          ),
                        if (manualBills.isNotEmpty)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFDBEAFE),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Icon(
                                      Icons.note_alt_rounded,
                                      size: 15,
                                      color: Color(0xFF034DA2),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Custom & Procedure Bills (${manualBills.length})',
                                    style: GoogleFonts.inter(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF0F172A),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              ...manualBills.map(
                                (bill) => DoctorBillCard(bill: bill),
                              ),
                            ],
                          ),
                      ];
                    }(),
                  ];
                }(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabPill(String label, int index) {
    final isSel = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: isSel ? RxTokens.primaryBlue : Colors.white,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSel ? null : RxTokens.cardShadow,
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
            color: isSel ? Colors.white : RxTokens.textLabel,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyTab(String title, String subtitle) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: RxTokens.cardShadow,
      ),
      child: Column(
        children: [
          const Icon(
            Icons.folder_open_rounded,
            size: 48,
            color: RxTokens.textHint,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: RxTokens.textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textMuted),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
