import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/models/record_model.dart';
import '../../../core/providers/records_provider.dart';
import '../../../core/services/firestore_collections.dart';
import '../../../receptionist/data/models/patient_rx.dart';
import '../../../receptionist/providers/receptionist_providers.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../providers/doctor_session_provider.dart';

/// Result object returned when a new patient is registered by the doctor
class AddPatientResult {
  final PatientRx patient;
  final String? initialComplaint;
  final List<MedicalReport> reports;

  const AddPatientResult({
    required this.patient,
    this.initialComplaint,
    this.reports = const [],
  });
}

/// Slide-up bottom sheet allowing doctors to register new patients directly
/// and optionally attach initial reports and consultation complaints.
class AddPatientSheet extends ConsumerStatefulWidget {
  const AddPatientSheet({super.key});

  static Future<AddPatientResult?> show(BuildContext context) {
    return showModalBottomSheet<AddPatientResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const AddPatientSheet(),
    );
  }

  @override
  ConsumerState<AddPatientSheet> createState() => _AddPatientSheetState();
}

class _AddPatientSheetState extends ConsumerState<AddPatientSheet> {
  final _phoneCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _guardianNameCtrl = TextEditingController();
  final _guardianRelationCtrl = TextEditingController();
  final _complaintCtrl = TextEditingController();

  AgeUnit _ageUnit = AgeUnit.years;
  Gender _gender = Gender.female;

  bool _isCheckingPhone = false;
  PatientRx? _existingPatient;
  bool _isSaving = false;

  String? _phoneError;
  String? _nameError;
  String? _ageError;

  final List<MedicalReport> _reports = [];

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _guardianNameCtrl.dispose();
    _guardianRelationCtrl.dispose();
    _complaintCtrl.dispose();
    super.dispose();
  }

  bool get _isUnder18 {
    final age = int.tryParse(_ageCtrl.text.trim());
    if (age == null) return false;
    if (_ageUnit == AgeUnit.months) return true;
    return age < 18;
  }

  String _normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) return '+91$digits';
    if (digits.length == 12 && digits.startsWith('91')) return '+$digits';
    return raw.trim();
  }

  Future<void> _checkPhone(String val) async {
    final digits = val.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length != 10) {
      if (_existingPatient != null) {
        setState(() => _existingPatient = null);
      }
      return;
    }

    setState(() {
      _isCheckingPhone = true;
      _phoneError = null;
    });

    final norm = _normalizePhone(digits);
    final repo = ref.read(patientsRepositoryProvider);
    final existing = await repo.findByPhone(norm);

    if (!mounted) return;
    setState(() {
      _isCheckingPhone = false;
      _existingPatient = existing;
      if (existing != null) {
        _phoneError = 'Patient with this number already exists';
      }
    });
  }

  Future<void> _pickReports() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'heic'],
        allowMultiple: true,
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;

      for (final file in result.files) {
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

        final report = MedicalReport(
          id: 'REP-${DateTime.now().millisecondsSinceEpoch}-${_reports.length}',
          name: '$initialName.$ext',
          extension: ext.toLowerCase(),
          uploadedAt: DateTime.now(),
          fileSizeBytes: file.size,
          localPath: kIsWeb ? '' : (file.path ?? ''),
          status: UploadStatus.success,
        );

        setState(() {
          _reports.add(report);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error picking files: $e')),
        );
      }
    }
  }

  Future<void> _submit() async {
    final phoneDigits = _phoneCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    final name = _nameCtrl.text.trim();
    final ageVal = int.tryParse(_ageCtrl.text.trim());

    bool valid = true;
    setState(() {
      _phoneError = null;
      _nameError = null;
      _ageError = null;

      if (phoneDigits.length != 10) {
        _phoneError = 'Please enter a valid 10-digit mobile number';
        valid = false;
      } else if (_existingPatient != null) {
        _phoneError = 'Patient with this number already exists';
        valid = false;
      }

      if (name.isEmpty) {
        _nameError = 'Patient full name is required';
        valid = false;
      }

      if (ageVal == null || ageVal <= 0) {
        _ageError = 'Enter a valid age';
        valid = false;
      }
    });

    if (!valid) return;

    setState(() => _isSaving = true);

    try {
      final doctor = ref.read(doctorSessionProvider);
      final normalizedPhone = _normalizePhone(phoneDigits);
      final newPatientId = 'PAT-${DateTime.now().millisecondsSinceEpoch}';

      final patient = PatientRx(
        id: newPatientId,
        phone: normalizedPhone,
        name: name,
        ageValue: ageVal!,
        ageUnit: _ageUnit,
        ageRecordedOn: DateTime.now(),
        gender: _gender,
        guardianName: _isUnder18 ? _guardianNameCtrl.text.trim() : null,
        guardianRelation: _isUnder18 ? _guardianRelationCtrl.text.trim() : null,
        source: PatientSource.reception,
        isRegistered: true,
        registrationFeeBilled: false,
        createdAt: DateTime.now(),
        createdBy: doctor.name,
      );

      // 1. Save patient to repository (Firestore + memory)
      final repo = ref.read(patientsRepositoryProvider);
      await repo.upsert(patient);

      // 2. Associate and save any picked medical reports
      final savedReports = <MedicalReport>[];
      for (final r in _reports) {
        final linkedReport = r.copyWith(
          patientId: patient.id,
          doctorId: r.doctorId ?? doctor.id,
          doctorName: r.doctorName ?? 'Dr. ${doctor.name}',
        );
        savedReports.add(linkedReport);
        ref.read(reportsProvider.notifier).addReport(linkedReport);

        // Firestore sync if connected
        try {
          await FirebaseFirestore.instance
              .collection(FirestoreCollections.medicalReports)
              .doc(linkedReport.id)
              .set(linkedReport.toJson(), SetOptions(merge: true));
        } catch (_) {}
      }

      if (!mounted) return;

      Navigator.of(context).pop(
        AddPatientResult(
          patient: patient,
          initialComplaint: _complaintCtrl.text.trim().isNotEmpty
              ? _complaintCtrl.text.trim()
              : null,
          reports: savedReports,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save patient: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctor = ref.watch(doctorSessionProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      margin: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Drag Handle & Header ───────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 16, 12),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: RxTokens.lightBlueBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.person_add_alt_1_rounded,
                        color: RxTokens.primaryBlue,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Add New Patient',
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: RxTokens.textDark,
                            ),
                          ),
                          Text(
                            'Direct clinical registration by Dr. ${doctor.name}',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              color: RxTokens.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded,
                          color: RxTokens.textMuted),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // ── Scrollable Form Body ───────────────────────────────────────────
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Mobile Phone Input
                  _buildFieldLabel('Phone Number *'),
                  RxInputContainer(
                    child: Row(
                      children: [
                        Text(
                          '+91 ',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: RxTokens.textDark,
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(10),
                            ],
                            style: GoogleFonts.inter(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: RxTokens.textDark,
                            ),
                            decoration: const InputDecoration(
                              hintText: '10-digit mobile number',
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding:
                                  EdgeInsets.symmetric(vertical: 12),
                            ),
                            onChanged: _checkPhone,
                          ),
                        ),
                        if (_isCheckingPhone)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                  ),
                  if (_phoneError != null) _buildFieldError(_phoneError!),

                  // Existing Patient Notice Card
                  if (_existingPatient != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline_rounded,
                              color: Color(0xFFD97706), size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Existing Patient: ${_existingPatient!.name}',
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF92400E),
                                  ),
                                ),
                                Text(
                                  '${_existingPatient!.ageLabel} · ${_existingPatient!.gender.name.toUpperCase()} · ${_existingPatient!.phone}',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: const Color(0xFFB45309),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).pop(
                                AddPatientResult(patient: _existingPatient!),
                              );
                            },
                            child: Text(
                              'Open',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: RxTokens.primaryBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // 2. Full Name
                  _buildFieldLabel('Full Name *'),
                  RxInputContainer(
                    child: TextField(
                      controller: _nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: RxTokens.textDark,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'e.g. S. Meenakshi Sundaram',
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 12),
                      ),
                      onChanged: (_) {
                        if (_nameError != null) {
                          setState(() => _nameError = null);
                        }
                      },
                    ),
                  ),
                  if (_nameError != null) _buildFieldError(_nameError!),

                  const SizedBox(height: 16),

                  // 3. Age & Unit + Gender in Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Age input
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildFieldLabel('Age *'),
                            RxInputContainer(
                              child: Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _ageCtrl,
                                      keyboardType: TextInputType.number,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.digitsOnly,
                                        LengthLimitingTextInputFormatter(3),
                                      ],
                                      style: GoogleFonts.inter(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                        color: RxTokens.textDark,
                                      ),
                                      decoration: const InputDecoration(
                                        hintText: '28',
                                        border: InputBorder.none,
                                        isDense: true,
                                        contentPadding: EdgeInsets.symmetric(
                                            vertical: 12),
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),
                                  DropdownButtonHideUnderline(
                                    child: DropdownButton<AgeUnit>(
                                      value: _ageUnit,
                                      icon: const Icon(
                                          Icons.arrow_drop_down_rounded,
                                          size: 18),
                                      items: const [
                                        DropdownMenuItem(
                                          value: AgeUnit.years,
                                          child: Text('Yrs'),
                                        ),
                                        DropdownMenuItem(
                                          value: AgeUnit.months,
                                          child: Text('Mos'),
                                        ),
                                      ],
                                      onChanged: (val) {
                                        if (val != null) {
                                          setState(() => _ageUnit = val);
                                        }
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_ageError != null) _buildFieldError(_ageError!),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Gender selector
                      Expanded(
                        flex: 6,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildFieldLabel('Gender *'),
                            Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: const Color(0xFFCBD5E1), width: 1),
                              ),
                              child: Row(
                                children: [
                                  _buildGenderTab(Gender.female, 'Female'),
                                  _buildGenderTab(Gender.male, 'Male'),
                                  _buildGenderTab(Gender.other, 'Other'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // 4. Guardian Details (conditional if < 18)
                  if (_isUnder18) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.family_restroom_rounded,
                                  size: 16, color: RxTokens.primaryBlue),
                              const SizedBox(width: 6),
                              Text(
                                'Guardian Details (Minor)',
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: RxTokens.primaryBlue,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                flex: 6,
                                child: RxInputContainer(
                                  child: TextField(
                                    controller: _guardianNameCtrl,
                                    textCapitalization: TextCapitalization.words,
                                    style: GoogleFonts.inter(
                                      fontSize: 13.5,
                                      color: RxTokens.textDark,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: 'Guardian Name',
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding: EdgeInsets.symmetric(
                                          vertical: 10),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 5,
                                child: RxInputContainer(
                                  child: TextField(
                                    controller: _guardianRelationCtrl,
                                    style: GoogleFonts.inter(
                                      fontSize: 13.5,
                                      color: RxTokens.textDark,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: 'Relationship',
                                      border: InputBorder.none,
                                      isDense: true,
                                      contentPadding: EdgeInsets.symmetric(
                                          vertical: 10),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // 5. Initial Complaint / Clinical Note (Optional)
                  _buildFieldLabel('Initial Complaint / Clinical Note (Optional)'),
                  RxInputContainer(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    child: TextField(
                      controller: _complaintCtrl,
                      maxLines: 2,
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        color: RxTokens.textDark,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'e.g. Right knee pain, routine pregnancy check',
                        border: InputBorder.none,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 6. Medical Reports / Attachments (Optional)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildFieldLabel('Attach Medical Reports (Optional)'),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: RxTokens.primaryBlue,
                          side: const BorderSide(
                              color: Color(0xFFCBD5E1), width: 1),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                        ),
                        onPressed: _pickReports,
                        icon: const Icon(Icons.attach_file_rounded, size: 16),
                        label: Text(
                          'Upload Files',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_reports.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ..._reports.asMap().entries.map((entry) {
                      final index = entry.key;
                      final report = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.description_rounded,
                                size: 18, color: RxTokens.primaryBlue),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                report.name,
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: RxTokens.textDark,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              report.formattedSize,
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: RxTokens.textMuted,
                              ),
                            ),
                            const SizedBox(width: 6),
                            InkWell(
                              onTap: () {
                                setState(() {
                                  _reports.removeAt(index);
                                });
                              },
                              child: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: Color(0xFFDC2626),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),

          // ── Bottom Action Bar ──────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Color(0xFFE2E8F0), width: 1),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RxTokens.textDark,
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed:
                        _isSaving ? null : () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancel',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: RxPrimaryButton(
                    label: 'Register Patient',
                    icon: Icons.check_circle_outline_rounded,
                    isLoading: _isSaving,
                    onPressed: _submit,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: RxTokens.textLabel,
        ),
      ),
    );
  }

  Widget _buildFieldError(String error) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, left: 4),
      child: Text(
        error,
        style: GoogleFonts.inter(
          fontSize: 11.5,
          color: const Color(0xFFDC2626),
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildGenderTab(Gender g, String label) {
    final selected = _gender == g;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _gender = g),
        child: Container(
          decoration: BoxDecoration(
            color: selected ? RxTokens.primaryBlue : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? Colors.white : RxTokens.textLabel,
            ),
          ),
        ),
      ),
    );
  }
}

