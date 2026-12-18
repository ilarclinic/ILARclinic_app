import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/data/doctors_data.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../doctor/data/models/doctor_clinic_rx.dart';
import '../../../../doctor/providers/doctor_providers.dart';

/// Admin tab to select a specific doctor and add/edit/toggle/delete their clinic locations.
class AdminDoctorLocationsTab extends ConsumerStatefulWidget {
  final void Function(String action, String target) onAudit;

  const AdminDoctorLocationsTab({super.key, required this.onAudit});

  @override
  ConsumerState<AdminDoctorLocationsTab> createState() =>
      _AdminDoctorLocationsTabState();
}

class _AdminDoctorLocationsTabState
    extends ConsumerState<AdminDoctorLocationsTab> {
  String _selectedDoctorId = DoctorsData.ramprasath.id;

  @override
  Widget build(BuildContext context) {
    final clinicsAsync =
        ref.watch(doctorClinicsByIdStreamProvider(_selectedDoctorId));

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Select Doctor',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: [
            ButtonSegment(
              value: DoctorsData.ramprasath.id,
              label: const Text('Dr. Ramprasath'),
            ),
            ButtonSegment(
              value: DoctorsData.anuradha.id,
              label: const Text('Dr. Anuradha'),
            ),
          ],
          selected: {_selectedDoctorId},
          onSelectionChanged: (v) =>
              setState(() => _selectedDoctorId = v.first),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Clinic Locations',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () => _openClinicEditor(null),
              icon: const Icon(Icons.add_location_alt_outlined, size: 17),
              label: const Text('Add Location'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        clinicsAsync.when(
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          ),
          error: (e, _) => Text('Error loading clinics: $e'),
          data: (clinics) {
            if (clinics.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: const Text(
                  'No custom clinic locations added yet for this doctor. Tap "Add Location" to create one.',
                ),
              );
            }
            return Column(
              children: clinics.map((clinic) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: AppColors.cardBorder),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                clinic.clinicName,
                                style: GoogleFonts.inter(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textDark,
                                ),
                              ),
                            ),
                            Switch(
                              value: clinic.isActive,
                              activeThumbColor: AppColors.primary,
                              onChanged: (v) async {
                                await ref
                                    .read(doctorClinicsRepositoryProvider)
                                    .toggleClinicActive(clinic.id, v);
                                widget.onAudit(
                                  v ? 'Activated Clinic' : 'Paused Clinic',
                                  '${clinic.clinicName} ($_selectedDoctorId)',
                                );
                              },
                            ),
                          ],
                        ),
                        if (clinic.address.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            clinic.address,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          '${clinic.daysLabel} · ${clinic.timeRanges.map((t) => t.shortRange).join(', ')}',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton.icon(
                              onPressed: () => _openClinicEditor(clinic),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text('Edit'),
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                  foregroundColor: AppColors.error),
                              onPressed: () async {
                                await ref
                                    .read(doctorClinicsRepositoryProvider)
                                    .deleteClinic(clinic.id);
                                widget.onAudit(
                                  'Deleted Clinic Location',
                                  clinic.clinicName,
                                );
                              },
                              icon: const Icon(Icons.delete_outline_rounded,
                                  size: 16),
                              label: const Text('Delete'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Future<void> _openClinicEditor(DoctorClinicRx? existing) async {
    final nameCtrl = TextEditingController(text: existing?.clinicName ?? '');
    final addrCtrl = TextEditingController(text: existing?.address ?? '');
    final mapCtrl = TextEditingController(text: existing?.mapUrl ?? '');
    bool sundayLeave = existing?.isSundayLeave ?? true;
    final selectedDays = Set<int>.from(
      existing?.weekdays ?? const [1, 2, 3, 4, 5, 6],
    );
    final ranges = List<ClinicTimeRangeRx>.from(
      existing?.timeRanges ??
          const [
            ClinicTimeRangeRx(
                startHour: 10, startMinute: 0, endHour: 13, endMinute: 0),
          ],
    );

    const dayLabels = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Add Clinic Location' : 'Edit Location'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Clinic Name *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addrCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Address'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: mapCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Google Maps URL'),
                ),
                const SizedBox(height: 12),
                const Text('Working Days',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: dayLabels.entries.map((e) {
                    final active = selectedDays.contains(e.key);
                    return FilterChip(
                      label: Text(e.value),
                      selected: active,
                      onSelected: (sel) {
                        setDlg(() {
                          if (sel) {
                            selectedDays.add(e.key);
                            if (e.key == 7) sundayLeave = false;
                          } else {
                            selectedDays.remove(e.key);
                            if (e.key == 7) sundayLeave = true;
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final clinic = DoctorClinicRx(
                  id: existing?.id ??
                      'clinic_${_selectedDoctorId}_${DateTime.now().millisecondsSinceEpoch}',
                  doctorId: _selectedDoctorId,
                  clinicName: nameCtrl.text.trim(),
                  address: addrCtrl.text.trim(),
                  mapUrl: mapCtrl.text.trim(),
                  weekdays: selectedDays.toList()..sort(),
                  isSundayLeave: sundayLeave,
                  timeRanges: ranges,
                  isActive: existing?.isActive ?? true,
                  updatedAt: DateTime.now(),
                );
                await ref
                    .read(doctorClinicsRepositoryProvider)
                    .saveClinic(clinic);
                widget.onAudit(
                  existing == null ? 'Added Clinic Location' : 'Edited Location',
                  '${clinic.clinicName} ($_selectedDoctorId)',
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
