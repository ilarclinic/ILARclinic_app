import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../data/models/doctor_clinic_rx.dart';
import '../../data/models/doctor_profile_rx.dart';
import '../../providers/doctor_providers.dart';

/// Card inside Doctor Profile & Settings allowing each doctor to configure
/// any number of clinics, available days (Mon–Sat + Sunday leave prompt),
/// and up to 3 custom consultation timing slots per clinic.
class DoctorClinicsManagerCard extends ConsumerWidget {
  final DoctorProfileRx doctor;

  const DoctorClinicsManagerCard({
    super.key,
    required this.doctor,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clinicsAsync = ref.watch(currentDoctorClinicsStreamProvider);
    final isPhone = RxBreakpoints.isPhone(context);

    return RxCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(
                Icons.local_hospital_outlined,
                size: 20,
                color: Color(0xFF034DA2),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Clinics & Consultation Schedule',
                  style: GoogleFonts.inter(
                    fontSize: isPhone ? 13 : 14,
                    fontWeight: FontWeight.w700,
                    color: RxTokens.textDark,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => _showClinicEditorDialog(context, ref, doctor),
                icon: const Icon(Icons.add, size: 15),
                label: Text(
                  isPhone ? 'Add' : 'Add Clinic',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF034DA2),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(
                    horizontal: isPhone ? 10 : 12,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Add your clinics, working days, Sunday leave status, and up to 3 consultation slots. Changes sync live to patient booking.',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: RxTokens.textSubtle,
            ),
          ),
          const SizedBox(height: 16),
          clinicsAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (e, _) => Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Color(0xFFDC2626),
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Error loading clinics: $e',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFFDC2626),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      ref.invalidate(currentDoctorClinicsStreamProvider);
                      ref.invalidate(allDoctorsClinicsStreamProvider);
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
            data: (clinics) {
              if (clinics.isEmpty) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        color: Color(0xFF034DA2),
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'No clinics configured yet for ${doctor.name}. Tap "Add Clinic" to set your locations, days, and timings.',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: RxTokens.textSubtle,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }

              return Column(
                children: clinics.map((clinic) {
                  return _ClinicItemTile(
                    clinic: clinic,
                    onEdit: () => _showClinicEditorDialog(
                      context,
                      ref,
                      doctor,
                      existing: clinic,
                    ),
                    onToggleActive: (val) async {
                      await ref
                          .read(doctorClinicsRepositoryProvider)
                          .toggleClinicActive(clinic.id, val);
                    },
                    onDelete: () => _confirmDeleteClinic(context, ref, clinic),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteClinic(
    BuildContext context,
    WidgetRef ref,
    DoctorClinicRx clinic,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Remove Clinic?',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Remove "${clinic.clinicName}" from ${doctor.name}\'s schedule? Patients will no longer see this clinic for booking.',
          style: GoogleFonts.inter(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ref.read(doctorClinicsRepositoryProvider).deleteClinic(clinic.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Removed "${clinic.clinicName}".'),
            backgroundColor: const Color(0xFF475569),
          ),
        );
      }
    }
  }

  Future<void> _showClinicEditorDialog(
    BuildContext context,
    WidgetRef ref,
    DoctorProfileRx doctor, {
    DoctorClinicRx? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.clinicName ?? '');
    final mapUrlCtrl = TextEditingController(text: existing?.mapUrl ?? '');
    final selectedWeekdays = <int>{
      ...(existing?.weekdays.where((d) => d >= 1 && d <= 6) ?? [1, 2, 3, 4, 5, 6]),
    };
    var isSundayLeave = existing?.isSundayLeave ?? true;
    final ranges = <ClinicTimeRangeRx>[
      ...(existing != null && existing.timeRanges.isNotEmpty
          ? existing.timeRanges
          : [
              const ClinicTimeRangeRx(
                startHour: 10,
                startMinute: 0,
                endHour: 13,
                endMinute: 0,
              ),
            ]),
    ];
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          Future<void> pickTime(int index, bool isStart) async {
            final current = ranges[index];
            final initial = isStart ? current.startTime : current.endTime;
            final picked = await showTimePicker(
              context: ctx,
              initialTime: initial,
            );
            if (picked == null) return;
            setDialogState(() {
              errorMsg = null;
              if (isStart) {
                ranges[index] = ClinicTimeRangeRx(
                  startHour: picked.hour,
                  startMinute: picked.minute,
                  endHour: current.endHour,
                  endMinute: current.endMinute,
                );
              } else {
                ranges[index] = ClinicTimeRangeRx(
                  startHour: current.startHour,
                  startMinute: current.startMinute,
                  endHour: picked.hour,
                  endMinute: picked.minute,
                );
              }
            });
          }

          return AlertDialog(
            title: Text(
              existing == null ? 'Add Clinic & Schedule' : 'Edit Clinic & Schedule',
              style: GoogleFonts.inter(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Clinic Name
                    Text(
                      'Clinic Name *',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: RxTokens.textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        hintText: 'e.g. ILAR Clinic – Perambur (BB Road)',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 2. Google Maps Link (Optional)
                    Text(
                      'Google Maps Link (optional)',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: RxTokens.textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: mapUrlCtrl,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(
                        hintText: 'https://maps.app.goo.gl/... or https://maps.google.com/...',
                        prefixIcon: const Icon(Icons.map_outlined, size: 18),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 3. Available Days (Mon – Sat)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Available Days (Mon – Sat) *',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: RxTokens.textDark,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setDialogState(() {
                              errorMsg = null;
                              if (selectedWeekdays.length == 6) {
                                selectedWeekdays.clear();
                              } else {
                                selectedWeekdays.addAll([1, 2, 3, 4, 5, 6]);
                              }
                            });
                          },
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 28),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            selectedWeekdays.length == 6
                                ? 'Clear all'
                                : 'Select Mon–Sat',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF034DA2),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final entry in const {
                          1: 'Mon',
                          2: 'Tue',
                          3: 'Wed',
                          4: 'Thu',
                          5: 'Fri',
                          6: 'Sat',
                        }.entries)
                          FilterChip(
                            label: Text(
                              entry.value,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: selectedWeekdays.contains(entry.key)
                                    ? Colors.white
                                    : RxTokens.textDark,
                              ),
                            ),
                            selected: selectedWeekdays.contains(entry.key),
                            selectedColor: const Color(0xFF034DA2),
                            checkmarkColor: Colors.white,
                            backgroundColor: const Color(0xFFF1F5F9),
                            onSelected: (selected) {
                              setDialogState(() {
                                errorMsg = null;
                                if (selected) {
                                  selectedWeekdays.add(entry.key);
                                } else {
                                  selectedWeekdays.remove(entry.key);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // 4. Explicit Sunday Leave Prompt
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Is Sunday a leave at this clinic?',
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF92400E),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: ChoiceChip(
                                  label: Center(
                                    child: Text(
                                      'Yes, Sunday Leave',
                                      style: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: isSundayLeave
                                            ? Colors.white
                                            : const Color(0xFF92400E),
                                      ),
                                    ),
                                  ),
                                  selected: isSundayLeave,
                                  selectedColor: const Color(0xFFD97706),
                                  backgroundColor: Colors.white,
                                  onSelected: (_) => setDialogState(() {
                                    isSundayLeave = true;
                                  }),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ChoiceChip(
                                  label: Center(
                                    child: Text(
                                      'No, Open Sunday',
                                      style: GoogleFonts.inter(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: !isSundayLeave
                                            ? Colors.white
                                            : const Color(0xFF15803D),
                                      ),
                                    ),
                                  ),
                                  selected: !isSundayLeave,
                                  selectedColor: const Color(0xFF15803D),
                                  backgroundColor: Colors.white,
                                  onSelected: (_) => setDialogState(() {
                                    isSundayLeave = false;
                                  }),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 5. Timings (Up to 3 slots)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Consultation Timings (${ranges.length}/3 slots)',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: RxTokens.textDark,
                          ),
                        ),
                        if (ranges.length < 3)
                          TextButton.icon(
                            onPressed: () {
                              setDialogState(() {
                                errorMsg = null;
                                // Sensible defaults for 2nd & 3rd slots
                                if (ranges.length == 1) {
                                  ranges.add(const ClinicTimeRangeRx(
                                    startHour: 14,
                                    startMinute: 0,
                                    endHour: 17,
                                    endMinute: 0,
                                  ));
                                } else {
                                  ranges.add(const ClinicTimeRangeRx(
                                    startHour: 18,
                                    startMinute: 0,
                                    endHour: 21,
                                    endMinute: 0,
                                  ));
                                }
                              });
                            },
                            icon: const Icon(Icons.add_circle_outline, size: 15),
                            label: Text(
                              'Add Slot',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF034DA2),
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 28),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...List.generate(ranges.length, (i) {
                      final slot = ranges[i];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: slot.isValid
                                ? const Color(0xFFE2E8F0)
                                : const Color(0xFFEF4444),
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(
                              'Slot ${i + 1}',
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF034DA2),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => pickTime(i, true),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 6,
                                  ),
                                  minimumSize: const Size(0, 34),
                                ),
                                child: Text(
                                  slot.startTime.format(ctx),
                                  style: GoogleFonts.inter(fontSize: 12),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                'to',
                                style: GoogleFonts.inter(
                                  fontSize: 11.5,
                                  color: RxTokens.textSubtle,
                                ),
                              ),
                            ),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => pickTime(i, false),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 6,
                                  ),
                                  minimumSize: const Size(0, 34),
                                ),
                                child: Text(
                                  slot.endTime.format(ctx),
                                  style: GoogleFonts.inter(fontSize: 12),
                                ),
                              ),
                            ),
                            if (ranges.length > 1)
                              IconButton(
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: Color(0xFFDC2626),
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 28,
                                  minHeight: 28,
                                ),
                                tooltip: 'Remove slot',
                                onPressed: () {
                                  setDialogState(() {
                                    errorMsg = null;
                                    ranges.removeAt(i);
                                  });
                                },
                              ),
                          ],
                        ),
                      );
                    }),

                    if (errorMsg != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorMsg!,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFDC2626),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF034DA2),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () async {
                  final clinicName = nameCtrl.text.trim();
                  if (clinicName.isEmpty) {
                    setDialogState(() => errorMsg = 'Please enter a clinic name.');
                    return;
                  }
                  final rawMapLink = mapUrlCtrl.text.trim();
                  if (rawMapLink.isNotEmpty) {
                    final parsedUri = Uri.tryParse(rawMapLink);
                    if (parsedUri == null ||
                        !(parsedUri.scheme == 'http' ||
                            parsedUri.scheme == 'https') ||
                        parsedUri.host.isEmpty) {
                      setDialogState(() => errorMsg =
                          'Please enter a valid Google Maps link (starting with https://).');
                      return;
                    }
                  }
                  if (selectedWeekdays.isEmpty && isSundayLeave) {
                    setDialogState(() => errorMsg =
                        'Please select at least one available day (or open Sunday).');
                    return;
                  }
                  if (ranges.isEmpty) {
                    setDialogState(
                        () => errorMsg = 'Please add at least 1 timing slot.');
                    return;
                  }
                  for (var i = 0; i < ranges.length; i++) {
                    if (!ranges[i].isValid) {
                      setDialogState(() => errorMsg =
                          'Slot ${i + 1}: End time must be after start time.');
                      return;
                    }
                    for (var j = i + 1; j < ranges.length; j++) {
                      if (ranges[i].overlapsWith(ranges[j])) {
                        setDialogState(() => errorMsg =
                            'Slot ${i + 1} and Slot ${j + 1} overlap. Please adjust timings.');
                        return;
                      }
                    }
                  }

                  final sortedRanges = [...ranges]..sort((a, b) =>
                      a.startTotalMinutes.compareTo(b.startTotalMinutes));
                  final effectiveDays = [
                    ...selectedWeekdays,
                    if (!isSundayLeave) 7,
                  ]..sort();

                  final clinic = DoctorClinicRx(
                    id: existing?.id ??
                        '${doctor.id}_clinic_${DateTime.now().millisecondsSinceEpoch}',
                    doctorId: doctor.id,
                    clinicName: clinicName,
                    address: (existing != null &&
                            !existing.address.startsWith('http'))
                        ? existing.address
                        : '',
                    mapUrl: mapUrlCtrl.text.trim(),
                    weekdays: effectiveDays,
                    isSundayLeave: isSundayLeave,
                    timeRanges: sortedRanges,
                    isActive: existing?.isActive ?? true,
                    updatedAt: DateTime.now(),
                  );

                  try {
                    await ref
                        .read(doctorClinicsRepositoryProvider)
                        .saveClinic(clinic);
                    ref.invalidate(currentDoctorClinicsStreamProvider);
                    ref.invalidate(allDoctorsClinicsStreamProvider);

                    if (context.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Saved "${clinic.clinicName}" for ${doctor.name}!',
                          ),
                          backgroundColor: const Color(0xFF15803D),
                        ),
                      );
                    }
                  } catch (e) {
                    setDialogState(() {
                      errorMsg = 'Failed to save clinic: $e';
                    });
                  }
                },
                child: Text(existing == null ? 'Save Clinic' : 'Update Clinic'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ClinicItemTile extends StatelessWidget {
  final DoctorClinicRx clinic;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggleActive;
  final VoidCallback onDelete;

  const _ClinicItemTile({
    required this.clinic,
    required this.onEdit,
    required this.onToggleActive,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: clinic.isActive
            ? Colors.white
            : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: clinic.isActive
              ? const Color(0xFFE2E8F0)
              : const Color(0xFFE2E8F0).withValues(alpha: 0.7),
        ),
        boxShadow: RxTokens.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header: Icon + Name/Map + Status Badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: clinic.isActive
                      ? const Color(0xFFEFF6FF)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.location_on_rounded,
                  size: 18,
                  color: clinic.isActive
                      ? RxTokens.primaryBlue
                      : RxTokens.textMuted,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      clinic.clinicName,
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: clinic.isActive
                            ? RxTokens.textDark
                            : RxTokens.textSubtle,
                      ),
                    ),
                    if (clinic.address.isNotEmpty &&
                        !clinic.address.startsWith('http')) ...[
                      const SizedBox(height: 2),
                      Text(
                        clinic.address,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          color: RxTokens.textMuted,
                        ),
                      ),
                    ],
                    if (clinic.mapUrl.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.map_outlined,
                            size: 12.5,
                            color: Color(0xFF034DA2),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Google Maps link attached',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF034DA2),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: clinic.isActive
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  clinic.isActive ? 'Open' : 'Paused',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: clinic.isActive
                        ? const Color(0xFF15803D)
                        : const Color(0xFFDC2626),
                  ),
                ),
              ),
            ],
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: Color(0xFFF1F5F9)),
          ),

          // 2. Days Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 13,
                  color: Color(0xFF034DA2),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    clinic.daysLabel,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF034DA2),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (clinic.timeRanges.isNotEmpty) ...[
            const SizedBox(height: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: clinic.timeRanges.asMap().entries.map((entry) {
                final idx = entry.key;
                final range = entry.value;
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: idx == clinic.timeRanges.length - 1 ? 0 : 6,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.access_time_rounded,
                          size: 14,
                          color: Color(0xFF034DA2),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            range.formattedRange,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1E3A8A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],

          const Padding(
            padding: EdgeInsets.only(top: 10, bottom: 6),
            child: Divider(height: 1, color: Color(0xFFF1F5F9)),
          ),

          // 3. Bottom Action Row: Active Switch + Edit/Delete Pills
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    SizedBox(
                      height: 28,
                      child: Switch.adaptive(
                        value: clinic.isActive,
                        activeTrackColor: const Color(0xFF034DA2),
                        onChanged: onToggleActive,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        clinic.isActive ? 'Accepting bookings' : 'Paused',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: RxTokens.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onEdit,
                  child: const Padding(
                    padding: EdgeInsets.all(7),
                    child: Icon(
                      Icons.edit_outlined,
                      size: 17,
                      color: Color(0xFF034DA2),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onDelete,
                  child: const Padding(
                    padding: EdgeInsets.all(7),
                    child: Icon(
                      Icons.delete_outline_rounded,
                      size: 17,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
