import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/record_model.dart';
import '../../../core/providers/records_provider.dart';
import '../../../core/services/firestore_collections.dart';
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
import '../billing/doctor_bill_creator_sheet.dart';
import '../billing/doctor_bill_review_sheet.dart';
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

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTabIndex;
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
      'Not Known'
    ];
    if (!bloodGroups.contains(selectedBloodGroup)) {
      selectedBloodGroup = 'O+';
    }

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                          .map((bg) =>
                              DropdownMenuItem(value: bg, child: Text(bg)))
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
                        fontSize: 13, color: RxTokens.textMuted),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide:
                          const BorderSide(color: Color(0xFFCBD5E1)),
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
              child: Text('Cancel',
                  style: GoogleFonts.inter(color: RxTokens.textMuted)),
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
                            'Clinical information updated for $patientName')),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleUploadReport() async {
    final source = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Add Patient Report / Photo',
                style: GoogleFonts.inter(
                  fontSize: 16.5,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Capture clinical symptoms or upload diagnostic records for this patient.',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.camera_alt_rounded, color: Color(0xFF2563EB)),
                ),
                title: Text(
                  'Take Photo (Camera)',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14.5),
                ),
                subtitle: const Text('Capture clinical lesion, wound, or test paper in real-time'),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.folder_open_rounded, color: Color(0xFF16A34A)),
                ),
                title: Text(
                  'Choose Files or Gallery',
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14.5),
                ),
                subtitle: const Text('Select PDF reports, scans, or images from device'),
                onTap: () => Navigator.pop(ctx, 'file'),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;

    if (source == 'camera') {
      await _handleCaptureCameraPhoto();
    } else {
      await _handlePickFiles();
    }
  }

  Future<void> _handleCaptureCameraPhoto() async {
    try {
      final picker = ImagePicker();
      final photo = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );
      if (photo == null) return;

      final bytes = await photo.readAsBytes();
      final ext = photo.name.split('.').last.toLowerCase();
      final safeExt = ext.isNotEmpty ? ext : 'jpg';

      final customName = await _showRenameDialog(
        'Clinical Photo ${DateFormat('dd MMM').format(DateTime.now())}',
      );
      if (customName == null || customName.trim().isEmpty) return;

      final currentDoctor = ref.read(doctorSessionProvider);
      final newRecord = MedicalReport(
        id: 'REP-${DateTime.now().millisecondsSinceEpoch}',
        name: '$customName.$safeExt',
        extension: safeExt,
        uploadedAt: DateTime.now(),
        fileSizeBytes: bytes.length,
        localPath: photo.path,
        status: UploadStatus.success,
        patientId: widget.patientId,
        doctorId: currentDoctor.id,
        doctorName: 'Dr. ${currentDoctor.name}',
        uploadedByRole: 'doctor',
        uploadedByName: 'Dr. ${currentDoctor.name}',
        uploadedById: currentDoctor.id,
      );

      ref.read(reportsProvider.notifier).addReport(newRecord);

      try {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.medicalReports)
            .doc(newRecord.id)
            .set(newRecord.toJson(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('Firestore medicalReports save notice: $e');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Clinical photo "$customName" captured and added!'),
            backgroundColor: const Color(0xFF16A34A),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Camera error: $e')),
        );
      }
    }
  }

  Future<void> _handlePickFiles() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'heic'],
        allowMultiple: true,
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;

      final filesToProcess = result.files.take(5).toList();

      for (final file in filesToProcess) {
        if (file.size > 10 * 1024 * 1024) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('${file.name} exceeds 10 MB limit')),
            );
          }
          continue;
        }

        final ext = file.extension ?? 'pdf';
        final initialName = file.name.replaceAll('.$ext', '');

        final customName = await _showRenameDialog(initialName);
        if (customName == null || customName.trim().isEmpty) continue;

        final currentDoctor = ref.read(doctorSessionProvider);
        final newRecord = MedicalReport(
          id: 'REP-${DateTime.now().millisecondsSinceEpoch}',
          name: '$customName.$ext',
          extension: ext.toLowerCase(),
          uploadedAt: DateTime.now(),
          fileSizeBytes: file.size,
          localPath: kIsWeb ? '' : (file.path ?? ''),
          status: UploadStatus.success,
          patientId: widget.patientId,
          doctorId: currentDoctor.id,
          doctorName: 'Dr. ${currentDoctor.name}',
          uploadedByRole: 'doctor',
          uploadedByName: 'Dr. ${currentDoctor.name}',
          uploadedById: currentDoctor.id,
        );

        ref.read(reportsProvider.notifier).addReport(newRecord);

        try {
          await FirebaseFirestore.instance
              .collection(FirestoreCollections.medicalReports)
              .doc(newRecord.id)
              .set(newRecord.toJson(), SetOptions(merge: true));
        } catch (_) {}
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reports uploaded successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Upload failed: $e')));
      }
    }
  }

  Future<void> _handleDeleteReport(MedicalReport doc) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Report?'),
        content: Text('Are you sure you want to permanently delete "${doc.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.read(reportsProvider.notifier).deleteReport(doc.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Report "${doc.name}" deleted.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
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
              style: GoogleFonts.inter(fontSize: 16.5, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          'This will retract the prescription. It will be immediately hidden from the patient app until you send it again.',
          style: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF475569)),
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Retract Rx'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(prescriptionsRepositoryProvider).unsendPrescription(rx.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Prescription retracted. Hidden from patient until re-sent.'),
            backgroundColor: Color(0xFFD97706),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<String?> _showRenameDialog(String initialValue) async {
    final ctrl = TextEditingController(text: initialValue);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Name Medical Document',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
        content: RxInputContainer(
          child: TextField(
            controller: ctrl,
            autofocus: true,
            style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textDark),
            decoration: const InputDecoration(
              hintText: 'e.g. Right Knee Standing X-Ray',
              border: InputBorder.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: RxTokens.textMuted,
              ),
            ),
          ),
          RxPrimaryButton(
            label: 'Save & Upload',
            height: 40,
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSendPrescription(
    PrescriptionRx rx,
    PatientRx patient,
  ) async {
    await ref.read(prescriptionsRepositoryProvider).sendToPatient(rx.id);

    if (!mounted) return;

    final triggerSms = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Prescription Sent',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
        content: Text(
          'Prescription is now live in the patient app. Send an SMS notification to ${patient.phone}?',
          style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Skip SMS',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: RxTokens.textMuted,
              ),
            ),
          ),
          RxPrimaryButton(
            label: 'Send SMS',
            height: 40,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (triggerSms == true) {
      final msg =
          'ILAR Clinic: Your prescription is ready. Open the ILAR Clinic app to view it.';
      final uri = Uri.parse(
        'sms:${patient.phone}?body=${Uri.encodeComponent(msg)}',
      );
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      }
    }
  }

  void _showPrescriptionViewer(PrescriptionRx rx) {
    String viewerLang = 'en';

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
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
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.description_outlined,
                              size: 18,
                              color: Color(0xFF034DA2),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Prescription · ${rx.date}',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            // Language switcher chips for doctor
                            Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: const Color(0xFFCBD5E1)),
                              ),
                              child: Row(
                                children: [
                                  for (final lang in [
                                    const {'code': 'en', 'label': 'EN'},
                                    const {'code': 'ta', 'label': 'தமிழ்'},
                                    const {'code': 'hi', 'label': 'हिन्दी'},
                                    const {'code': 'ml', 'label': 'മലയാളം'},
                                    const {'code': 'te', 'label': 'తెలుగు'},
                                  ])
                                    GestureDetector(
                                      onTap: () => setDialogState(() => viewerLang = lang['code']!),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: viewerLang == lang['code'] ? const Color(0xFF034DA2) : Colors.transparent,
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        child: Text(
                                          lang['label']!,
                                          style: GoogleFonts.inter(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: viewerLang == lang['code'] ? Colors.white : const Color(0xFF475569),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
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
    final allRecords = ref.watch(reportsProvider);
    final doctor = ref.watch(doctorSessionProvider);
    final doctorVisibleRecords = allRecords
        .where((doc) => doc.isVisibleToDoctor(doctor.id))
        .toList();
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
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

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
        if (bPhone10 == pPhone10 || bPhoneDigits.contains(pPhone10) || bPid10 == pPhone10) {
          combinedBills[b.id] = b;
          continue;
        }
      }
      if (b.patientName.trim().isNotEmpty &&
          b.patientName.trim().toLowerCase() == patient.name.trim().toLowerCase()) {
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
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: RxTokens.softBluePill,
                        child: Text(
                          patient.name.isNotEmpty
                              ? patient.name[0].toUpperCase()
                              : 'P',
                          style: GoogleFonts.inter(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: RxTokens.primaryBlue,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              patient.name,
                              style: GoogleFonts.inter(
                                fontSize: 18,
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
                                  parts.add('${g[0].toUpperCase()}${g.substring(1)}');
                                }
                                final p = RxFormatters.formatPhone(patient.phone).trim();
                                if (p.isNotEmpty) {
                                  parts.add(p);
                                }
                                return Text(
                                  parts.join(' · '),
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    color: RxTokens.textMuted,
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: const Color(0xFFBFDBFE)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.water_drop_outlined, size: 14, color: RxTokens.primaryBlue),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Blood: ${patient.bloodGroup?.isNotEmpty == true ? patient.bloodGroup! : 'Not set'}',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: RxTokens.primaryBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF2F2),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: const Color(0xFFFECACA)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.warning_amber_rounded, size: 14, color: Color(0xFFDC2626)),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Allergies: ${patient.allergies?.isNotEmpty == true ? patient.allergies! : 'None / NKDA'}',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFFDC2626),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                InkWell(
                                  onTap: () => _showEditClinicalInfoDialog(patient),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: RxTokens.cardBg,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: RxTokens.borderLight),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.edit_outlined, size: 13, color: RxTokens.primaryBlue),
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
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // ── Tab Navigation (Old Rx | Reports | Bills) ─────────────────
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildTabPill(
                        'Old Prescriptions (${patientPrescriptions.length})',
                        0,
                      ),
                      const SizedBox(width: 8),
                      _buildTabPill(
                        'Reports (${doctorVisibleRecords.length})',
                        1,
                      ),
                      const SizedBox(width: 8),
                      _buildTabPill('Bills (${patientBills.length})', 2),
                      const SizedBox(width: 12),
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
                            Icons.upload_file_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          label: Text(
                            'Add Report',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: _handleUploadReport,
                        )
                      else if (_selectedTab == 2)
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
                          onPressed: () => DoctorBillCreatorSheet.show(context, patient),
                        ),
                    ],
                  ),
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
                                Text(
                                  rx.date,
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: RxTokens.textDark,
                                  ),
                                ),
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
                            Row(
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
                                const SizedBox(width: 8),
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
                                  const SizedBox(width: 8),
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
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFFFEF3C7),
                                        foregroundColor: const Color(0xFFB45309),
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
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

                // ── Tab 1: Reports ──────────────────────────────────────────
                if (_selectedTab == 1) ...[
                  if (doctorVisibleRecords.isEmpty)
                    _buildEmptyTab(
                      'No reports for Dr. ${doctor.name}',
                      'Diagnostic reports and lab scans uploaded for Dr. ${doctor.name} or shared clinic-wide will appear here.',
                    )
                  else
                    ...doctorVisibleRecords.map((doc) {
                      final targetDoc = (doc.doctorName != null &&
                              doc.doctorName!.isNotEmpty)
                          ? doc.doctorName!
                          : (doc.doctorId == 'anuradha'
                              ? 'Dr. Anuradha'
                              : (doc.doctorId == 'ramprasath'
                                  ? 'Dr. Ramprasath'
                                  : 'Both Doctors'));

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: RxTokens.cardShadow,
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: RxTokens.inputFill,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.description_rounded,
                                color: RxTokens.primaryBlue,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    doc.name,
                                    style: GoogleFonts.inter(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: RxTokens.textDark,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${RxFormatters.formatDateShort(doc.uploadedAt)} · ${doc.formattedSize}',
                                    style: GoogleFonts.inter(
                                      fontSize: 12,
                                      color: RxTokens.textMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: doc.uploadedByRole == 'doctor'
                                              ? const Color(0xFFDCFCE7)
                                              : (doc.uploadedByRole ==
                                                      'receptionist'
                                                  ? const Color(0xFFF3E8FF)
                                                  : const Color(0xFFDBEAFE)),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              doc.uploadedByRole == 'doctor'
                                                  ? Icons
                                                      .medical_services_outlined
                                                  : (doc.uploadedByRole ==
                                                          'receptionist'
                                                      ? Icons
                                                          .support_agent_rounded
                                                      : Icons
                                                          .person_outline_rounded),
                                              size: 11,
                                              color: doc.uploadedByRole ==
                                                      'doctor'
                                                  ? const Color(0xFF15803D)
                                                  : (doc.uploadedByRole ==
                                                          'receptionist'
                                                      ? const Color(0xFF7E22CE)
                                                      : const Color(
                                                          0xFF1D4ED8)),
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'By ${doc.uploadedByName}',
                                              style: GoogleFonts.inter(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                                color: doc.uploadedByRole ==
                                                        'doctor'
                                                    ? const Color(0xFF15803D)
                                                    : (doc.uploadedByRole ==
                                                            'receptionist'
                                                        ? const Color(
                                                            0xFF7E22CE)
                                                        : const Color(
                                                            0xFF1D4ED8)),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF1F5F9),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'Access: $targetDoc',
                                          style: GoogleFonts.inter(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFF475569),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.open_in_new_rounded,
                                size: 20,
                                color: RxTokens.primaryBlue,
                              ),
                              tooltip: 'Open Document',
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Opening ${doc.name}...'),
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: Color(0xFFEF4444),
                              ),
                              tooltip: 'Delete Report',
                              onPressed: () => _handleDeleteReport(doc),
                            ),
                          ],
                        ),
                      );
                    }),
                ],

                // ── Tab 2: Bills ─────────────────────────────────────────────
                if (_selectedTab == 2) ...[
                  if (patientBills.isEmpty)
                    _buildEmptyTab(
                      'No bills yet',
                      'Bills created for ${patient.name} will appear here.',
                    )
                  else ...() {
                    final rxBills = patientBills
                        .where((b) =>
                            b.billSource == 'rx_generated' ||
                            b.prescriptionId != null)
                        .toList();
                    final manualBills = patientBills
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
                                  child: const Icon(Icons.receipt_long_rounded,
                                      size: 15, color: Color(0xFF16A34A)),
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
                              (bill) =>
                                  _buildPatientBillCard(bill, patient, doctor),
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
                                  child: const Icon(Icons.note_alt_rounded,
                                      size: 15, color: Color(0xFF034DA2)),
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
                              (bill) =>
                                  _buildPatientBillCard(bill, patient, doctor),
                            ),
                          ],
                        ),
                    ];
                  }(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPatientBillCard(
    BillRx bill,
    PatientRx patient,
    dynamic doctor,
  ) {
    final isAuthor = bill.doctorName == doctor.name || bill.createdByRole == 'doctor';
    final isAwaitingReview = bill.isPendingReview;
    final isRejected = bill.isRejected;
    final isPaid = bill.isPaid;

    String sourceLabel;
    if (bill.billSource == 'doctor_manual') {
      sourceLabel = 'Doctor Manual';
    } else if (bill.billSource == 'receptionist_created') {
      sourceLabel = 'Receptionist';
    } else {
      sourceLabel = 'Rx Consultation';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: RxTokens.cardShadow,
        border: isAwaitingReview
            ? Border.all(color: const Color(0xFFFDE68A), width: 1.5)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: ID, Date, Badges
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          bill.id,
                          style: GoogleFonts.inter(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: RxTokens.textDark,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            sourceLabel,
                            style: GoogleFonts.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: RxTokens.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${bill.date} · Created by ${bill.createdByRole == 'receptionist' ? 'Receptionist' : bill.doctorName}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: RxTokens.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  RxStatusBadge(
                    label: isPaid ? 'PAID' : 'PENDING',
                    bgColor: isPaid
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFFEF3C7),
                    textColor: isPaid
                        ? const Color(0xFF15803D)
                        : const Color(0xFFB45309),
                  ),
                  if (isAwaitingReview) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Text(
                        'REVIEW NEEDED',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFB45309),
                        ),
                      ),
                    ),
                  ] else if (isRejected) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'REJECTED',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFDC2626),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),

          if (bill.rejectionReason != null &&
              bill.rejectionReason!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Reason: ${bill.rejectionReason}',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFFDC2626),
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 10),

          // Items breakdown
          ...bill.items.map((item) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: RxTokens.textDark,
                      ),
                    ),
                  ),
                  Text(
                    RxFormatters.formatCurrency(item.amount),
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: RxTokens.textDark,
                    ),
                  ),
                ],
              ),
            );
          }),

          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Amount',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: RxTokens.textDark,
                ),
              ),
              Text(
                RxFormatters.formatCurrency(bill.totalAmount),
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: RxTokens.primaryBlue,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Actions
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (isAwaitingReview)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: RxTokens.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(Icons.rate_review_outlined, size: 16),
                  label: Text(
                    'Review Bill',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => DoctorBillReviewSheet.show(context, bill),
                ),

              // Toggle payment status
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: isPaid
                      ? const Color(0xFFB45309)
                      : const Color(0xFF15803D),
                  side: BorderSide(
                    color: isPaid
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFFBBF7D0),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: Icon(
                  isPaid
                      ? Icons.undo_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 16,
                ),
                label: Text(
                  isPaid ? 'Mark Unpaid' : 'Mark Paid',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: () async {
                  await ref
                      .read(doctorBillingServiceProvider)
                      .togglePaymentStatus(bill);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isPaid
                              ? 'Bill marked as Unpaid'
                              : 'Bill marked as Paid!',
                        ),
                      ),
                    );
                  }
                },
              ),

              // Send SMS button (Deferred per requirements)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: RxTokens.primaryBlue,
                  side: const BorderSide(color: Color(0xFFBFDBFE)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: const Icon(Icons.sms_outlined, size: 16),
                label: Text(
                  'Send SMS (coming soon)',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Bill receipt SMS will be sent to ${bill.patientPhone} (coming soon).',
                      ),
                    ),
                  );
                },
              ),

              // Delete bill if author
              if (isAuthor)
                IconButton(
                  tooltip: 'Delete Bill',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                    size: 20,
                  ),
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Delete Bill'),
                        content: Text(
                          'Are you sure you want to delete bill ${bill.id}? This cannot be undone.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFDC2626),
                            ),
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text(
                              'Delete',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    );

                    if (confirm == true) {
                      await ref
                          .read(doctorBillingServiceProvider)
                          .deleteBill(bill.id);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Bill ${bill.id} deleted')),
                        );
                      }
                    }
                  },
                ),
            ],
          ),
        ],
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
