import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/data/doctors_data.dart';
import '../../../../core/models/appointment_model.dart';
import '../../../../core/providers/appointments_provider.dart';
import '../../../../core/providers/doctors_schedule_provider.dart';
import '../../../../core/services/firestore_collections.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/center_loading_overlay.dart';
import '../../services/admin_operations_service.dart';

enum AdminAppointmentDateScope { all, day, week, month }

/// Live stream of ALL clinic appointments for the Admin Super Console.
final adminAppointmentsStreamProvider =
    StreamProvider.autoDispose<List<Appointment>>((ref) {
  try {
    return FirebaseFirestore.instance
        .collection(FirestoreCollections.appointments)
        .snapshots()
        .map((snap) {
      final list = <Appointment>[];
      for (final doc in snap.docs) {
        try {
          final data = Map<String, dynamic>.from(doc.data());
          data['id'] ??= doc.id;
          list.add(Appointment.fromJson(data));
        } catch (_) {}
      }
      list.sort((a, b) => b.dateTime.compareTo(a.dateTime));
      return list;
    });
  } catch (_) {
    return Stream.value(const <Appointment>[]);
  }
});

/// Admin tab for Reading, Editing, and Deleting clinic appointments.
class AdminAppointmentsTab extends ConsumerStatefulWidget {
  final void Function(String action, String target) onAudit;

  const AdminAppointmentsTab({super.key, required this.onAudit});

  @override
  ConsumerState<AdminAppointmentsTab> createState() =>
      _AdminAppointmentsTabState();
}

class _AdminAppointmentsTabState extends ConsumerState<AdminAppointmentsTab> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  AppointmentStatus? _statusFilter;
  AdminAppointmentDateScope _dateScope = AdminAppointmentDateScope.all;
  DateTime _selectedDate = DateTime.now();
  String? _doctorFilter;
  String? _patientFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showReadEditDialog(Appointment apt) async {
    var status = apt.status;
    var selectedDoctor = DoctorsData.findById(apt.doctor.id) ?? DoctorsData.ramprasath;
    var dateTime = apt.dateTime;
    final locationCtrl = TextEditingController(text: apt.locationName);
    final reasonCtrl = TextEditingController(text: apt.reasonForVisit ?? '');
    final cancelReasonCtrl =
        TextEditingController(text: apt.cancelReason ?? '');

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Appointment ${apt.bookingRef}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Patient: ${apt.patientName} (${apt.patientPhone})',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedDoctor.id,
                  decoration: const InputDecoration(
                    labelText: 'Doctor',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: DoctorsData.all
                      .map((d) => DropdownMenuItem(
                            value: d.id,
                            child: Text(d.name),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setDlg(() => selectedDoctor = DoctorsData.findById(v) ?? DoctorsData.ramprasath);
                    }
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<AppointmentStatus>(
                  initialValue: status,
                  decoration: const InputDecoration(
                    labelText: 'Status',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: AppointmentStatus.values
                      .map((s) => DropdownMenuItem(
                            value: s,
                            child: Text(s.name.toUpperCase()),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => status = v);
                  },
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Date & Time',
                      style: TextStyle(fontSize: 12)),
                  subtitle: Text(
                    DateFormat('EEE, d MMM yyyy · h:mm a').format(dateTime),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  trailing: const Icon(Icons.edit_calendar_rounded),
                  onTap: () async {
                    final pickedDate = await showDatePicker(
                      context: ctx,
                      initialDate: dateTime,
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2030),
                    );
                    if (pickedDate == null || !ctx.mounted) return;
                    final pickedTime = await showTimePicker(
                      context: ctx,
                      initialTime: TimeOfDay.fromDateTime(dateTime),
                    );
                    if (pickedTime == null) return;
                    setDlg(() {
                      dateTime = DateTime(
                        pickedDate.year,
                        pickedDate.month,
                        pickedDate.day,
                        pickedTime.hour,
                        pickedTime.minute,
                      );
                    });
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: locationCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Clinic Location',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reasonCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Reason for Visit',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                if (status == AppointmentStatus.cancelled) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: cancelReasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Cancel Reason',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
            ElevatedButton(
              onPressed: () async {
                final updated = apt.copyWith(
                  doctor: selectedDoctor,
                  dateTime: dateTime,
                  locationName: locationCtrl.text.trim(),
                  status: status,
                  reasonForVisit: reasonCtrl.text.trim(),
                  cancelReason: cancelReasonCtrl.text.trim().isEmpty
                      ? null
                      : cancelReasonCtrl.text.trim(),
                );
                await AdminOperationsService().updateAppointment(updated);
                widget.onAudit(
                  'Edited Appointment (${updated.status.name})',
                  '${updated.bookingRef} · ${updated.patientName}',
                );
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                }
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.primary,
                      content: Text('Appointment ${updated.bookingRef} updated.'),
                    ),
                  );
                }
              },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteAppointment(Appointment apt) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Appointment?'),
        content: Text(
          'Permanently delete ${apt.bookingRef} for ${apt.patientName}?',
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
    if (confirm != true || !mounted) return;
    await CenterLoadingOverlay.run(
      context,
      () => AdminOperationsService().deleteAppointment(apt),
      message: 'Deleting appointment...',
    );
    widget.onAudit(
      'Deleted Appointment',
      '${apt.bookingRef} · ${apt.patientName}',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.error,
        content: Text('Appointment ${apt.bookingRef} deleted.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final streamApts = ref.watch(adminAppointmentsStreamProvider).valueOrNull;
    final fallbackApts = ref.watch(appointmentsProvider);
    final allApts =
        (streamApts != null && streamApts.isNotEmpty) ? streamApts : fallbackApts;
    final liveDoctors = ref.watch(liveDoctorsProvider);

    final doctorNames = <String>{
      ...liveDoctors.map((d) => d.name.trim()),
      ...allApts.map((a) => a.doctor.name.trim()).where((n) => n.isNotEmpty),
    }.toList()
      ..sort();

    final patientNames = allApts
        .map((a) => a.patientName.trim())
        .where((n) => n.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final anchor = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    );

    final filtered = allApts.where((a) {
      if (_statusFilter != null && a.status != _statusFilter) return false;
      if (_doctorFilter != null &&
          a.doctor.name.trim().toLowerCase() != _doctorFilter!.toLowerCase()) {
        return false;
      }
      if (_patientFilter != null &&
          a.patientName.trim().toLowerCase() != _patientFilter!.toLowerCase()) {
        return false;
      }

      final aptDay = DateTime(a.dateTime.year, a.dateTime.month, a.dateTime.day);
      switch (_dateScope) {
        case AdminAppointmentDateScope.day:
          if (aptDay != anchor) return false;
        case AdminAppointmentDateScope.week:
          final weekStart = anchor.subtract(Duration(days: anchor.weekday - 1));
          final weekEnd = weekStart.add(const Duration(days: 6));
          if (aptDay.isBefore(weekStart) || aptDay.isAfter(weekEnd)) return false;
        case AdminAppointmentDateScope.month:
          if (aptDay.year != anchor.year || aptDay.month != anchor.month) {
            return false;
          }
        case AdminAppointmentDateScope.all:
          break;
      }

      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        return a.bookingRef.toLowerCase().contains(q) ||
            a.patientName.toLowerCase().contains(q) ||
            a.patientPhone.toLowerCase().contains(q) ||
            a.doctor.name.toLowerCase().contains(q);
      }
      return true;
    }).toList()
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

    final hasCustomFilter = _statusFilter != null ||
        _dateScope != AdminAppointmentDateScope.all ||
        _doctorFilter != null ||
        _patientFilter != null ||
        _query.isNotEmpty;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v.trim()),
            decoration: InputDecoration(
              hintText: 'Search booking ref, patient, phone or doctor...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.cardBorder),
              ),
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Row(
            children: [
              // Date Scope & Calendar Picker
              ActionChip(
                avatar: const Icon(
                  Icons.calendar_month_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
                label: Text(
                  _dateScope == AdminAppointmentDateScope.all
                      ? 'Pick Date'
                      : DateFormat('d MMM yyyy').format(_selectedDate),
                ),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    firstDate: DateTime(2024),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() {
                      _selectedDate = picked;
                      if (_dateScope == AdminAppointmentDateScope.all) {
                        _dateScope = AdminAppointmentDateScope.day;
                      }
                    });
                  }
                },
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('All Dates'),
                selected: _dateScope == AdminAppointmentDateScope.all,
                onSelected: (_) =>
                    setState(() => _dateScope = AdminAppointmentDateScope.all),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Day'),
                selected: _dateScope == AdminAppointmentDateScope.day,
                onSelected: (_) =>
                    setState(() => _dateScope = AdminAppointmentDateScope.day),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Week'),
                selected: _dateScope == AdminAppointmentDateScope.week,
                onSelected: (_) =>
                    setState(() => _dateScope = AdminAppointmentDateScope.week),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Month'),
                selected: _dateScope == AdminAppointmentDateScope.month,
                onSelected: (_) =>
                    setState(() => _dateScope = AdminAppointmentDateScope.month),
              ),
              const SizedBox(width: 8),

              // Doctor Filter
              PopupMenuButton<String>(
                tooltip: 'Filter by Doctor',
                onSelected: (val) => setState(
                  () => _doctorFilter = val == '__ALL__' ? null : val,
                ),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: '__ALL__',
                    child: Text('All Doctors'),
                  ),
                  ...doctorNames.map(
                    (name) => PopupMenuItem(value: name, child: Text(name)),
                  ),
                ],
                child: Chip(
                  avatar: const Icon(Icons.medical_services_outlined, size: 15),
                  label: Text(_doctorFilter ?? 'All Doctors'),
                ),
              ),
              const SizedBox(width: 6),

              // Patient Filter
              PopupMenuButton<String>(
                tooltip: 'Filter by Patient',
                onSelected: (val) => setState(
                  () => _patientFilter = val == '__ALL__' ? null : val,
                ),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: '__ALL__',
                    child: Text('All Patients'),
                  ),
                  ...patientNames.map(
                    (name) => PopupMenuItem(value: name, child: Text(name)),
                  ),
                ],
                child: Chip(
                  avatar: const Icon(Icons.person_outline_rounded, size: 15),
                  label: Text(_patientFilter ?? 'All Patients'),
                ),
              ),
              const SizedBox(width: 6),

              if (hasCustomFilter)
                ActionChip(
                  avatar: const Icon(
                    Icons.refresh_rounded,
                    size: 15,
                    color: AppColors.error,
                  ),
                  label: const Text(
                    'Reset',
                    style: TextStyle(color: AppColors.error),
                  ),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() {
                      _query = '';
                      _statusFilter = null;
                      _dateScope = AdminAppointmentDateScope.all;
                      _doctorFilter = null;
                      _patientFilter = null;
                    });
                  },
                ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('All Status'),
                selected: _statusFilter == null,
                onSelected: (_) => setState(() => _statusFilter = null),
              ),
              const SizedBox(width: 6),
              ...AppointmentStatus.values.map((s) => Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(s.name.toUpperCase()),
                      selected: _statusFilter == s,
                      onSelected: (_) => setState(() => _statusFilter = s),
                    ),
                  )),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('No appointments match filter.'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final apt = filtered[i];
                    final dtStr = DateFormat('d MMM yyyy · h:mm a')
                        .format(apt.dateTime);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.cardBorder),
                      ),
                      child: ListTile(
                        onTap: () => _showReadEditDialog(apt),
                        title: Text(
                          '${apt.patientName} · ${apt.bookingRef}',
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${apt.doctor.name} · $dtStr\nStatus: ${apt.status.name.toUpperCase()} · ${apt.locationName}',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                        isThreeLine: true,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Read / Edit',
                              icon: const Icon(Icons.edit_outlined,
                                  color: AppColors.primary, size: 20),
                              onPressed: () => _showReadEditDialog(apt),
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: AppColors.error, size: 20),
                              onPressed: () => _deleteAppointment(apt),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
