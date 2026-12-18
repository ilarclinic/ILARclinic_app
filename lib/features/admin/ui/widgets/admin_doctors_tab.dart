import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/data/doctors_data.dart';
import '../../../../core/models/doctor_model.dart';
import '../../../../core/providers/doctors_schedule_provider.dart';
import '../../../../core/services/firestore_collections.dart';
import '../../../../core/theme/app_colors.dart';

/// Admin tab to view core specialists and add/edit/delete extra doctors
/// (e.g. Junior Doctors, Visiting Specialists) with tags, degrees, and bios.
class AdminDoctorsTab extends ConsumerWidget {
  final void Function(String action, String target) onAudit;

  const AdminDoctorsTab({super.key, required this.onAudit});

  static const List<String> _presetTags = [
    'Junior Doctor',
    'Consultant',
    'Visiting Specialist',
    'Resident Doctor',
    'Associate Specialist',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final extraDocsAsync = ref.watch(extraDoctorsStreamProvider);
    final extraDocs = extraDocsAsync.valueOrNull ?? const <Doctor>[];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Clinic Doctors Directory',
                      style: GoogleFonts.inter(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Add extra doctors (e.g. Junior Doctor) with degrees & details shown in the Patient App.',
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const Text('Add Doctor'),
                onPressed: () => _openDoctorEditor(context),
              ),
            ],
          ),
          const SizedBox(height: 18),

          Text(
            'CORE SPECIALISTS (${DoctorsData.all.length})',
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          ...DoctorsData.all.map(
            (doc) => _buildDoctorCard(
              context: context,
              doctor: doc,
              isCore: true,
            ),
          ),

          const SizedBox(height: 18),
          Text(
            'EXTRA DOCTORS (${extraDocs.length})',
            style: GoogleFonts.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          if (extraDocs.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.medical_services_outlined,
                    size: 34,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No extra doctors added yet',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap "Add Doctor" above to add a Junior Doctor or Visiting Specialist.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            )
          else
            ...extraDocs.map(
              (doc) => _buildDoctorCard(
                context: context,
                doctor: doc,
                isCore: false,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDoctorCard({
    required BuildContext context,
    required Doctor doctor,
    required bool isCore,
  }) {
    final badgeText = isCore
        ? 'Core Specialist'
        : (doctor.roleTag.isNotEmpty ? doctor.roleTag : 'Doctor');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                child: Text(
                  doctor.initials,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          doctor.name,
                          style: GoogleFonts.inter(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isCore
                                ? const Color(0xFFEFF6FF)
                                : const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badgeText,
                            style: GoogleFonts.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isCore
                                  ? AppColors.primary
                                  : const Color(0xFF047857),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${doctor.specialty}${doctor.credentials.isNotEmpty ? ' · ${doctor.credentials}' : ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (doctor.shortBio.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              doctor.shortBio,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textDark.withValues(alpha: 0.8),
              ),
            ),
          ],
          if (!isCore) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  doctor.isActive ? 'Visible in Patient App' : 'Hidden',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: doctor.isActive
                        ? const Color(0xFF047857)
                        : AppColors.textMuted,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Edit Doctor',
                  icon: const Icon(
                    Icons.edit_outlined,
                    size: 19,
                    color: AppColors.primary,
                  ),
                  onPressed: () => _openDoctorEditor(context, existing: doctor),
                ),
                IconButton(
                  tooltip: 'Delete Doctor',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: Colors.redAccent,
                  ),
                  onPressed: () => _deleteDoctor(context, doctor),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _deleteDoctor(BuildContext context, Doctor doctor) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Extra Doctor?'),
        content: Text('Remove ${doctor.name} (${doctor.roleTag}) from the clinic directory?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    await FirebaseFirestore.instance
        .collection(FirestoreCollections.doctors)
        .doc(doctor.id)
        .delete();
    onAudit('Removed Extra Doctor', doctor.name);
  }

  Future<void> _openDoctorEditor(
    BuildContext context, {
    Doctor? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? 'Dr. ');
    final tagCtrl = TextEditingController(
      text: existing?.roleTag.isNotEmpty == true
          ? existing!.roleTag
          : 'Junior Doctor',
    );
    final degreesCtrl = TextEditingController(text: existing?.credentials ?? '');
    final specialtyCtrl = TextEditingController(
      text: existing?.specialty ?? 'Orthopaedics',
    );
    final bioCtrl = TextEditingController(text: existing?.shortBio ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    bool isActive = existing?.isActive ?? true;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            existing == null ? 'Add Extra Doctor' : 'Edit Doctor',
            style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Doctor Name *',
                      hintText: 'e.g. Dr. Karthik S.',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Tag / Designation',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _presetTags.map((tag) {
                      final selected = tagCtrl.text.trim() == tag;
                      return ChoiceChip(
                        label: Text(tag, style: const TextStyle(fontSize: 11.5)),
                        selected: selected,
                        onSelected: (_) =>
                            setDialogState(() => tagCtrl.text = tag),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: tagCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Custom Tag *',
                      hintText: 'e.g. Junior Doctor',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: degreesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Degrees / Credentials *',
                      hintText: 'e.g. MBBS, MS Ortho',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: specialtyCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Specialty *',
                      hintText: 'e.g. Orthopaedics / Gynaecology',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: bioCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'About / Details',
                      hintText: 'Short clinical bio shown in Our Doctors...',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone (optional)',
                      hintText: '10-digit mobile number',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show in Patient App (Our Doctors)'),
                    value: isActive,
                    onChanged: (v) => setDialogState(() => isActive = v),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      errorMsg!,
                      style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final tag = tagCtrl.text.trim();
                final degrees = degreesCtrl.text.trim();
                final spec = specialtyCtrl.text.trim();
                if (name.length < 3 || degrees.isEmpty || spec.isEmpty) {
                  setDialogState(
                    () => errorMsg = 'Please enter Name, Degrees, and Specialty.',
                  );
                  return;
                }
                final id = existing?.id ??
                    'doc_${DateTime.now().millisecondsSinceEpoch}';
                final doc = Doctor.fromJson({
                  'id': id,
                  'name': name,
                  'roleTag': tag.isEmpty ? 'Junior Doctor' : tag,
                  'specialty': spec,
                  'specialtySubtitle': spec,
                  'credentials': degrees,
                  'shortBio': bioCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'isActive': isActive,
                  'isCore': false,
                });

                await FirebaseFirestore.instance
                    .collection(FirestoreCollections.doctors)
                    .doc(id)
                    .set(doc.toJson(), SetOptions(merge: true));

                onAudit(
                  existing == null ? 'Added Extra Doctor' : 'Updated Extra Doctor',
                  '${doc.name} (${doc.roleTag})',
                );
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
              },
              child: Text(existing == null ? 'Save Doctor' : 'Update Doctor'),
            ),
          ],
        ),
      ),
    );

    nameCtrl.dispose();
    tagCtrl.dispose();
    degreesCtrl.dispose();
    specialtyCtrl.dispose();
    bioCtrl.dispose();
    phoneCtrl.dispose();
  }
}
