import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/models/record_model.dart';
import '../../../core/providers/records_provider.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/services/clinic_notification_service.dart';
import '../../../core/services/firestore_collections.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/initials_avatar.dart';
import 'prescription_viewer_screen.dart';

/// Records screen featuring Prescriptions (digital letterhead view) and
/// Medical Reports with upload, rename, and view capabilities.
class RecordsScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;
  final bool triggerUploadShake;

  const RecordsScreen({
    super.key,
    this.initialTabIndex = 0,
    this.triggerUploadShake = false,
  });

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen>
    with SingleTickerProviderStateMixin {
  late int _selectedTabIndex;
  late AnimationController _shakeController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _selectedTabIndex = widget.initialTabIndex;
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 1.28,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.28,
          end: 0.95,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 0.95,
          end: 1.12,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.12,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: 20,
      ),
    ]).animate(_shakeController);

    _shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -7.0), weight: 15),
      TweenSequenceItem(tween: Tween(begin: -7.0, end: 7.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 7.0, end: -5.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: -5.0, end: 5.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 5.0, end: -2.0), weight: 15),
      TweenSequenceItem(tween: Tween(begin: -2.0, end: 0.0), weight: 10),
    ]).animate(_shakeController);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final session = ref.read(sessionProvider);
        if (session.phone.isNotEmpty) {
          final user = ref.read(userProvider);
          ref
              .read(prescriptionsProvider.notifier)
              .loadForPatient(session.phone, patientName: user.fullName);
          ref.read(reportsProvider.notifier).loadForPatient(session.phone);
        }
      }
    });

    if (widget.triggerUploadShake) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _shakeController.forward(from: 0.0);
        }
      });
    }
  }

  @override
  void didUpdateWidget(RecordsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex) {
      setState(() => _selectedTabIndex = widget.initialTabIndex);
    }
    if (widget.triggerUploadShake) {
      _shakeController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _handleUploadReport() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'heic'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;

      // 10 MB limit check
      if (file.size > 10 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('File exceeds 10 MB size limit.'),
              backgroundColor: AppColors.error,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }

      final ext = file.extension ?? 'pdf';
      final initialName = file.name.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '');

      if (!mounted) return;

      // Prompt for report name and target doctor access
      final uploadConfig = await _showUploadReportDialog(
        initialValue: initialName,
      );

      if (uploadConfig == null) return;

      final session = ref.read(sessionProvider);
      final user = ref.read(userProvider);
      final patientName = user.fullName.isNotEmpty
          ? user.fullName
          : (session.name.isNotEmpty ? session.name : 'Patient');
      final reportId = 'rep_${DateTime.now().millisecondsSinceEpoch}';
      final newReport = MedicalReport(
        id: reportId,
        name: uploadConfig.reportName,
        extension: ext,
        uploadedAt: DateTime.now(),
        fileSizeBytes: file.size,
        localPath: kIsWeb ? '' : (file.path ?? ''),
        status: UploadStatus.uploading,
        uploadProgress: 0.1,
        patientId: session.phone,
        doctorId: uploadConfig.doctorId,
        doctorName: uploadConfig.doctorName,
        uploadedByRole: 'patient',
        uploadedByName: patientName,
        uploadedById: session.phone,
      );

      ref.read(reportsProvider.notifier).addReport(newReport);
      setState(() => _selectedTabIndex = 1); // Switch to reports tab

      // Simulate smooth upload progress
      for (double p = 0.3; p <= 1.0; p += 0.35) {
        await Future.delayed(const Duration(milliseconds: 400));
        ref.read(reportsProvider.notifier).updateReportProgress(reportId, p);
      }

      ref.read(reportsProvider.notifier).completeUpload(reportId);

      // Persist to Cloud Firestore so it syncs across app
      try {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.medicalReports)
            .doc(reportId)
            .set(
              newReport.copyWith(status: UploadStatus.success, uploadProgress: 1.0).toJson(),
              SetOptions(merge: true),
            );

        // Notify Doctors and Receptionists via ClinicNotificationService
        final user = ref.read(userProvider);
        final patientName = user.fullName.isNotEmpty
            ? user.fullName
            : (session.name.isNotEmpty ? session.name : 'Patient');

        await ClinicNotificationService.onReportUploaded(
          patientName: patientName,
          patientPhone: session.phone,
          reportName: uploadConfig.reportName,
          doctorId: uploadConfig.doctorId,
          doctorName: uploadConfig.doctorName,
        );
      } catch (e) {
        debugPrint('Firestore medicalReports sync notice: $e');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Report "${uploadConfig.reportName}" shared with ${uploadConfig.doctorName}!'),
            backgroundColor: AppColors.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error selecting file: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  /// Interactive dialog allowing patient to enter report name and select target doctor.
  Future<_ReportUploadConfig?> _showUploadReportDialog({
    required String initialValue,
  }) async {
    final controller = TextEditingController(text: initialValue);
    String selectedDocId = 'both';
    String selectedDocName = 'Both Doctors';

    return showDialog<_ReportUploadConfig>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.upload_file_rounded,
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Upload Medical Report',
                    style: GoogleFonts.inter(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Report Title',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'e.g. Blood Test, Ultrasound, X-Ray',
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Which doctor should have access?',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Select the specialist doctor to review this report.',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Option 1: Dr. Anuradha
                  _DoctorSelectTile(
                    doctorId: 'anuradha',
                    doctorName: 'Dr. Anuradha',
                    specialty: 'Obstetrics & Gynecology',
                    avatarEmoji: '👩‍⚕️',
                    isSelected: selectedDocId == 'anuradha',
                    onTap: () {
                      setDialogState(() {
                        selectedDocId = 'anuradha';
                        selectedDocName = 'Dr. Anuradha';
                      });
                    },
                  ),
                  const SizedBox(height: 8),

                  // Option 2: Dr. Ramprasath
                  _DoctorSelectTile(
                    doctorId: 'ramprasath',
                    doctorName: 'Dr. Ramprasath',
                    specialty: 'Orthopedic Surgeon',
                    avatarEmoji: '👨‍⚕️',
                    isSelected: selectedDocId == 'ramprasath',
                    onTap: () {
                      setDialogState(() {
                        selectedDocId = 'ramprasath';
                        selectedDocName = 'Dr. Ramprasath';
                      });
                    },
                  ),
                  const SizedBox(height: 8),

                  // Option 3: Both Doctors
                  _DoctorSelectTile(
                    doctorId: 'both',
                    doctorName: 'Both Doctors',
                    specialty: 'General Clinic Access',
                    avatarEmoji: '🏥',
                    isSelected: selectedDocId == 'both',
                    onTap: () {
                      setDialogState(() {
                        selectedDocId = 'both';
                        selectedDocName = 'Both Doctors';
                      });
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text('Cancel', style: AppTextStyles.muted),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 0,
                ),
                onPressed: () {
                  final text = controller.text.trim();
                  if (text.isEmpty) return;
                  Navigator.of(ctx).pop(
                    _ReportUploadConfig(
                      reportName: text,
                      doctorId: selectedDocId,
                      doctorName: selectedDocName,
                    ),
                  );
                },
                child: const Text(
                  'Upload',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<String?> _showRenameDialog({
    required String title,
    required String initialValue,
    String actionLabel = 'Save',
  }) async {
    final controller = TextEditingController(text: initialValue);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: AppTextStyles.titleMedium),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Report Name',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: AppTextStyles.muted),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: Text(
              actionLabel,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ref.watch(appLocalizationsProvider);
    final prescriptions = ref.watch(prescriptionsProvider);
    final reports = ref.watch(reportsProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),

              // ── Header Row: Title + Upload CTA ────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.records,
                        style: GoogleFonts.inter(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Prescriptions and diagnostic reports',
                        style: AppTextStyles.caption.copyWith(
                          fontSize: 13,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  AnimatedBuilder(
                    animation: _shakeController,
                    builder: (context, child) {
                      return Transform.translate(
                        offset: Offset(_shakeAnimation.value, 0),
                        child: Transform.scale(
                          scale: _scaleAnimation.value,
                          child: child,
                        ),
                      );
                    },
                    child: GestureDetector(
                      onTap: _handleUploadReport,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x33034DA2),
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.upload_file_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── Tab Switcher ──────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B254E),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF1E3A6D)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _PillTabItem(
                        title: l10n.prescriptionsTab,
                        isSelected: _selectedTabIndex == 0,
                        onTap: () => setState(() => _selectedTabIndex = 0),
                      ),
                    ),
                    Expanded(
                      child: _PillTabItem(
                        title: l10n.reportsTab,
                        isSelected: _selectedTabIndex == 1,
                        onTap: () => setState(() => _selectedTabIndex = 1),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── Tab Content ───────────────────────────────────────────────
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () async {
                    final session = ref.read(sessionProvider);
                    final user = ref.read(userProvider);
                    await Future.wait([
                      ref.read(prescriptionsProvider.notifier).loadForPatient(
                            session.phone,
                            patientName: user.fullName,
                          ),
                      ref.read(reportsProvider.notifier).loadForPatient(session.phone),
                    ]);
                  },
                  child: _selectedTabIndex == 0
                      ? _buildPrescriptionsTab(prescriptions)
                      : _buildReportsTab(reports),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrescriptionsTab(List<Prescription> list) {
    if (list.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.description_outlined,
                size: 48,
                color: AppColors.textMuted.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 12),
              Text(
                'No prescriptions',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Prescriptions from your doctor will appear here.',
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 80),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 110, top: 4),
      itemCount: list.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final rx = list[index];
        return _PrescriptionCard(
          prescription: rx,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PrescriptionViewerScreen(prescription: rx),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReportsTab(List<MedicalReport> list) {
    if (list.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.folder_shared_outlined,
                size: 48,
                color: AppColors.textMuted.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 12),
              Text(
                'No medical reports',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Upload lab results or diagnostic documents.',
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 20),
              AnimatedBuilder(
                animation: _shakeController,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(_shakeAnimation.value, 0),
                    child: Transform.scale(
                      scale: _scaleAnimation.value,
                      child: child,
                    ),
                  );
                },
                child: ElevatedButton.icon(
                  onPressed: _handleUploadReport,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 11,
                    ),
                  ),
                  icon: const Icon(
                    Icons.upload_file_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                  label: Text(
                    'Upload Report',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 80),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 110, top: 4),
      itemCount: list.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final report = list[index];
        return _ReportTile(
          report: report,
          onRename: () async {
            final newName = await _showRenameDialog(
              title: 'Rename Report',
              initialValue: report.name,
            );
            if (newName != null && newName.trim().isNotEmpty) {
              ref
                  .read(reportsProvider.notifier)
                  .renameReport(report.id, newName.trim());
            }
          },
          onDelete: () => _handleDeleteReport(context, report),
        );
      },
    );
  }

  Future<void> _handleDeleteReport(
    BuildContext context,
    MedicalReport report,
  ) async {
    final canDelete = report.canDeleteBy('patient');
    if (!canDelete) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.lock_outline_rounded, color: Color(0xFF64748B)),
              const SizedBox(width: 8),
              Text(
                'Deletion Locked',
                style: GoogleFonts.inter(fontSize: 16.5, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Text(
            'Patients can only delete reports within 5 minutes of upload. Since more than 5 minutes have passed, only your doctor can remove this report from your record.',
            style: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF475569)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    final remainingSecs = report.remainingDeleteSeconds();
    final mins = remainingSecs ~/ 60;
    final secs = remainingSecs % 60;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.delete_outline, color: AppColors.error),
            const SizedBox(width: 8),
            Text(
              'Delete Report?',
              style: GoogleFonts.inter(fontSize: 16.5, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          'You can delete this report within 5 minutes of upload (${mins}m ${secs}s remaining). Are you sure you want to permanently delete "${report.name}.${report.extension}"?',
          style: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(reportsProvider.notifier).deleteReport(report.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Report "${report.name}.${report.extension}" deleted.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

class _ReportTile extends ConsumerWidget {
  final MedicalReport report;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  const _ReportTile({
    required this.report,
    required this.onRename,
    required this.onDelete,
  });

  IconData _getFileIcon() {
    final e = report.extension.toLowerCase();
    if (e == 'pdf') return Icons.picture_as_pdf_rounded;
    if (e == 'png' || e == 'jpg' || e == 'jpeg') return Icons.image_rounded;
    return Icons.insert_drive_file_rounded;
  }

  Color _getFileColor() {
    final e = report.extension.toLowerCase();
    if (e == 'pdf') return const Color(0xFFE53935);
    if (e == 'png' || e == 'jpg' || e == 'jpeg') return const Color(0xFF1E88E5);
    return AppColors.secondary;
  }

  Future<void> _viewFile(BuildContext context) async {
    if (report.localPath.isNotEmpty) {
      final res = await OpenFilex.open(report.localPath);
      if (res.type != ResultType.done && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('File viewer: ${res.message}'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Opening ${report.name}.${report.extension}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = ref.watch(appLocalizationsProvider);
    final dateStr = DateFormat('d MMM yyyy').format(report.uploadedAt);
    final isUploading = report.status == UploadStatus.uploading;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0B254E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF1E3A6D)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: isUploading ? null : () => _viewFile(context),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF163768),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF234B87)),
                      ),
                      child: Icon(
                        _getFileIcon(),
                        size: 24,
                        color: _getFileColor(),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${report.name}.${report.extension}',
                            style: GoogleFonts.inter(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$dateStr · ${report.formattedSize}',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF93C5FD),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              // 1. Uploaded by tag
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF163768),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: const Color(0xFF234B87),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      report.uploadedByRole == 'doctor'
                                          ? Icons.medical_services_outlined
                                          : (report.uploadedByRole ==
                                                  'receptionist'
                                              ? Icons.support_agent_rounded
                                              : Icons.person_outline_rounded),
                                      size: 11,
                                      color: const Color(0xFF93C5FD),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '${l10n.uploadedBy} ${report.uploadedByRole == 'patient' ? (report.uploadedByName.isNotEmpty ? (report.uploadedByName == 'You' ? l10n.uploadedByYou : report.uploadedByName) : l10n.uploadedByYou) : report.uploadedByName}',
                                      style: GoogleFonts.inter(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF93C5FD),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // 2. Doctor access tag
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF163768),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: const Color(0xFF234B87),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      report.doctorId == 'anuradha'
                                          ? Icons.female_rounded
                                          : (report.doctorId == 'ramprasath'
                                              ? Icons.male_rounded
                                              : Icons.people_outline_rounded),
                                      size: 11,
                                      color: const Color(0xFF93C5FD),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      report.doctorId == 'anuradha'
                                          ? 'Dr. Anuradha only'
                                          : (report.doctorId == 'ramprasath'
                                              ? 'Dr. Ramprasath only'
                                              : (report.doctorName != null &&
                                                      report.doctorName!.isNotEmpty
                                                  ? report.doctorName!
                                                  : 'Both Doctors')),
                                      style: GoogleFonts.inter(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF93C5FD),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // 3. 5-minute deletion status tag
                              if (report.canDeleteBy('patient')) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2.5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF064E3B)
                                        .withValues(alpha: 0.6),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                        color: const Color(0xFF059669)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.timer_outlined,
                                          size: 11, color: Color(0xFF6EE7B7)),
                                      const SizedBox(width: 4),
                                      Text(
                                        l10n.deleteMinsLeft(
                                            (report.remainingDeleteSeconds() +
                                                    59) ~/
                                                60),
                                        style: GoogleFonts.inter(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF6EE7B7),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ] else ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2.5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E293B)
                                        .withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                        color: const Color(0xFF334155)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.lock_outline_rounded,
                                          size: 11, color: Color(0xFF94A3B8)),
                                      const SizedBox(width: 4),
                                      Text(
                                        l10n.lockedDoctorOnly,
                                        style: GoogleFonts.inter(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (!isUploading)
                      PopupMenuButton<String>(
                        icon: Icon(
                          Icons.more_vert_rounded,
                          color: Colors.white.withValues(alpha: 0.8),
                          size: 20,
                        ),
                        onSelected: (val) {
                          if (val == 'rename') onRename();
                          if (val == 'delete') onDelete();
                        },
                        itemBuilder: (ctx) {
                          final canDelete = report.canDeleteBy('patient');
                          final remainingMins =
                              (report.remainingDeleteSeconds() + 59) ~/ 60;
                          return [
                            const PopupMenuItem(
                              value: 'rename',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 18),
                                  SizedBox(width: 8),
                                  Text('Rename'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(
                                    canDelete
                                        ? Icons.delete_outline
                                        : Icons.lock_outline_rounded,
                                    size: 18,
                                    color: canDelete
                                        ? AppColors.error
                                        : const Color(0xFF94A3B8),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    canDelete
                                        ? l10n.deleteMinsLeft(remainingMins)
                                        : l10n.lockedDoctorOnly,
                                    style: TextStyle(
                                      color: canDelete
                                          ? AppColors.error
                                          : const Color(0xFF94A3B8),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ];
                        },
                      ),
                  ],
                ),
                if (isUploading) ...[
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: report.uploadProgress,
                    backgroundColor: const Color(0xFF163768),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF60A5FA),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PillTabItem extends StatelessWidget {
  final String title;
  final bool isSelected;
  final VoidCallback onTap;

  const _PillTabItem({
    required this.title,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? Colors.white.withValues(alpha: 0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: isSelected
              ? Border.all(color: Colors.white.withValues(alpha: 0.25))
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          title,
          style: GoogleFonts.inter(
            fontSize: 13.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? Colors.white
                : Colors.white.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }
}

class _PrescriptionCard extends StatelessWidget {
  final Prescription prescription;
  final VoidCallback onTap;

  const _PrescriptionCard({required this.prescription, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('dd MMM yyyy').format(prescription.issuedAt);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0B254E),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF1E3A6D)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Doctor's Profile Picture
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                          width: 1.5,
                        ),
                      ),
                      child: ClipOval(
                        child: prescription.doctorPhotoAsset != null
                            ? Image.asset(
                                prescription.doctorPhotoAsset!,
                                fit: BoxFit.cover,
                                alignment: Alignment.topCenter,
                                errorBuilder: (_, _, _) => InitialsAvatar.forDoctor(
                                  prescription.doctorInitials ?? 'DR',
                                  size: 44,
                                ),
                              )
                            : InitialsAvatar.forDoctor(
                                prescription.doctorInitials ?? 'DR',
                                size: 44,
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            prescription.doctorName,
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            prescription.specialty,
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF93C5FD),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 14,
                          color: Color(0xFF93C5FD),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          dateStr,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Text(
                          'Ref: ${prescription.bookingRef ?? 'ICA1000'}',
                          style: GoogleFonts.firaCode(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF93C5FD),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 12,
                          color: Colors.white.withValues(alpha: 0.6),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Helper model for report upload configurations.
class _ReportUploadConfig {
  final String reportName;
  final String doctorId;
  final String doctorName;

  const _ReportUploadConfig({
    required this.reportName,
    required this.doctorId,
    required this.doctorName,
  });
}

/// Selectable doctor card tile in report upload modal.
class _DoctorSelectTile extends StatelessWidget {
  final String doctorId;
  final String doctorName;
  final String specialty;
  final String avatarEmoji;
  final bool isSelected;
  final VoidCallback onTap;

  const _DoctorSelectTile({
    required this.doctorId,
    required this.doctorName,
    required this.specialty,
    required this.avatarEmoji,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? const Color(0xFF3B82F6) : const Color(0xFFE2E8F0),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Text(avatarEmoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doctorName,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: isSelected
                          ? const Color(0xFF1E3A8A)
                          : const Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    specialty,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              isSelected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_off_rounded,
              size: 18,
              color: isSelected
                  ? const Color(0xFF3B82F6)
                  : const Color(0xFF94A3B8),
            ),
          ],
        ),
      ),
    );
  }
}
