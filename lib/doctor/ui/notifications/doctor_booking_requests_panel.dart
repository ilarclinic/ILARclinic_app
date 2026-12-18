import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/appointments_provider.dart';
import '../../../receptionist/data/models/visit_rx.dart';
import '../../../receptionist/providers/receptionist_providers.dart';
import '../../providers/doctor_session_provider.dart';

/// Filter mode for pending future booking requests.
enum BookingDateFilter { all, today, tomorrow, custom }

/// Filters pending online booking requests for [doctorId] from today onward,
/// optionally narrowed to a specific date filter.
List<VisitRx> filterDoctorBookingRequests({
  required List<VisitRx> visits,
  required String doctorId,
  required BookingDateFilter filter,
  DateTime? customDate,
  DateTime? nowOverride,
}) {
  final now = nowOverride ?? DateTime.now();
  final todayStart = DateTime(now.year, now.month, now.day);
  final tomorrowStart = todayStart.add(const Duration(days: 1));
  final todayYmd = DateFormat('yyyy-MM-dd').format(todayStart);
  final tomorrowYmd = DateFormat('yyyy-MM-dd').format(tomorrowStart);
  final customYmd =
      customDate != null ? DateFormat('yyyy-MM-dd').format(customDate) : null;

  final filtered = visits.where((v) {
    if (v.doctorId != doctorId) return false;
    if (v.source != VisitSource.online) return false;
    if (v.status != VisitStatus.booked) return false;

    final visitDate = DateTime.tryParse(v.date);
    if (visitDate != null) {
      final visitDay = DateTime(visitDate.year, visitDate.month, visitDate.day);
      if (visitDay.isBefore(todayStart)) return false;
    }

    switch (filter) {
      case BookingDateFilter.today:
        return v.date == todayYmd;
      case BookingDateFilter.tomorrow:
        return v.date == tomorrowYmd;
      case BookingDateFilter.custom:
        return customYmd != null ? v.date == customYmd : true;
      case BookingDateFilter.all:
        return true;
    }
  }).toList();

  filtered.sort((a, b) {
    final aTime = a.slotStart ?? DateTime.tryParse(a.date) ?? a.createdAt;
    final bTime = b.slotStart ?? DateTime.tryParse(b.date) ?? b.createdAt;
    return aTime.compareTo(bTime);
  });

  return filtered;
}

/// Ultra-minimal right-side panel inside [DoctorNotificationsTab] displaying
/// all future pending patient booking requests for the logged-in doctor,
/// with simple date filters and 1-tap Accept / Reject actions.
class DoctorBookingRequestsPanel extends ConsumerStatefulWidget {
  const DoctorBookingRequestsPanel({super.key});

  @override
  ConsumerState<DoctorBookingRequestsPanel> createState() =>
      _DoctorBookingRequestsPanelState();
}

class _DoctorBookingRequestsPanelState
    extends ConsumerState<DoctorBookingRequestsPanel> {
  BookingDateFilter _dateFilter = BookingDateFilter.all;
  DateTime? _customDate;
  final Set<String> _processingIds = {};

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _customDate ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 90)),
    );
    if (picked != null) {
      setState(() {
        _customDate = picked;
        _dateFilter = BookingDateFilter.custom;
      });
    }
  }

  Future<void> _acceptRequest(VisitRx visit) async {
    if (_processingIds.contains(visit.id)) return;
    setState(() => _processingIds.add(visit.id));

    try {
      await ref
          .read(visitsRepositoryProvider)
          .setStatus(visit.id, VisitStatus.waiting);

      final aptId = (visit.appointmentId != null &&
              visit.appointmentId!.isNotEmpty)
          ? visit.appointmentId!
          : (visit.id.startsWith('visit_')
              ? visit.id.replaceFirst('visit_', '')
              : visit.id);

      await ref.read(appointmentsProvider.notifier).confirmAppointment(
            aptId,
            patientPhone: visit.phone,
            patientName: visit.patientName,
            doctorId: visit.doctorId,
            appointmentDateTime:
                visit.slotStart ?? DateTime.tryParse(visit.date),
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Confirmed booking for ${visit.patientName}'),
            backgroundColor: const Color(0xFF15803D),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not confirm booking: $e'),
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _processingIds.remove(visit.id));
    }
  }

  Future<void> _rejectRequest(VisitRx visit) async {
    if (_processingIds.contains(visit.id)) return;

    const reasons = [
      'Doctor Unavailable',
      'Slot Full',
      'Reschedule Needed',
    ];
    String selectedReason = reasons.first;
    final noteCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            'Reject Booking?',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${visit.patientName} · ${_formatSlotLabel(visit)}',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF475569),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: reasons.map((r) {
                  final isSel = selectedReason == r;
                  return ChoiceChip(
                    label: Text(
                      r,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: isSel ? Colors.white : const Color(0xFF334155),
                      ),
                    ),
                    selected: isSel,
                    selectedColor: const Color(0xFFDC2626),
                    backgroundColor: const Color(0xFFF1F5F9),
                    onSelected: (_) => setDialogState(() => selectedReason = r),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: InputDecoration(
                  hintText: 'Optional note for patient',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                elevation: 0,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Reject'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;
    final finalReason = noteCtrl.text.trim().isNotEmpty
        ? noteCtrl.text.trim()
        : selectedReason;

    setState(() => _processingIds.add(visit.id));
    try {
      await ref.read(visitsRepositoryProvider).cancel(visit.id, finalReason);

      final aptId = (visit.appointmentId != null &&
              visit.appointmentId!.isNotEmpty)
          ? visit.appointmentId!
          : (visit.id.startsWith('visit_')
              ? visit.id.replaceFirst('visit_', '')
              : visit.id);

      await ref.read(appointmentsProvider.notifier).rejectAppointmentByDoctor(
            aptId,
            reason: finalReason,
            patientPhone: visit.phone,
            doctorId: visit.doctorId,
            appointmentDateTime:
                visit.slotStart ?? DateTime.tryParse(visit.date),
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Rejected booking for ${visit.patientName}'),
            backgroundColor: const Color(0xFF475569),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not reject booking: $e'),
            backgroundColor: const Color(0xFFDC2626),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _processingIds.remove(visit.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final doctor = ref.watch(doctorSessionProvider);
    final visits = ref.watch(visitsStreamProvider).valueOrNull ?? [];

    final requests = filterDoctorBookingRequests(
      visits: visits,
      doctorId: doctor.id,
      filter: _dateFilter,
      customDate: _customDate,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Minimal Header ────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Booking Requests',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF0F172A),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (requests.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Text(
                          '${requests.length}',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF034DA2),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.calendar_today_rounded,
                  size: 18,
                  color: _dateFilter == BookingDateFilter.custom
                      ? const Color(0xFF034DA2)
                      : const Color(0xFF64748B),
                ),
                tooltip: 'Filter by date',
                onPressed: _pickCustomDate,
              ),
            ],
          ),
        ),

        // ── Simple Date Filter Chips ──────────────────────────────────────
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Row(
            children: [
              _dateChip('All Dates', BookingDateFilter.all),
              const SizedBox(width: 8),
              _dateChip('Today', BookingDateFilter.today),
              const SizedBox(width: 8),
              _dateChip('Tomorrow', BookingDateFilter.tomorrow),
              if (_dateFilter == BookingDateFilter.custom &&
                  _customDate != null) ...[
                const SizedBox(width: 8),
                InputChip(
                  label: Text(
                    DateFormat('d MMM').format(_customDate!),
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  selected: true,
                  selectedColor: const Color(0xFF034DA2),
                  showCheckmark: false,
                  deleteIcon:
                      const Icon(Icons.close, size: 14, color: Colors.white),
                  onDeleted: () => setState(() {
                    _customDate = null;
                    _dateFilter = BookingDateFilter.all;
                  }),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 8),
        const Divider(height: 1, color: Color(0xFFE2E8F0)),

        // ── Requests Feed ─────────────────────────────────────────────────
        Expanded(
          child: requests.isEmpty
              ? _buildEmptyState()
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  itemCount: requests.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    return _buildRequestCard(requests[index]);
                  },
                ),
        ),
      ],
    );
  }

  Widget _dateChip(String label, BookingDateFilter mode) {
    final isSelected = _dateFilter == mode;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => setState(() => _dateFilter = mode),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF034DA2) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF034DA2)
                : const Color(0xFFCBD5E1),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Widget _buildRequestCard(VisitRx visit) {
    final isBusy = _processingIds.contains(visit.id);
    final slotLabel = _formatSlotLabel(visit);
    final reason = visit.reason?.trim() ?? '';
    final showReason =
        reason.isNotEmpty && !reason.startsWith('Online Booking');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Line 1: Patient Name + Date/Time Pill
          Row(
            children: [
              Expanded(
                child: Text(
                  visit.patientName.isNotEmpty ? visit.patientName : 'Patient',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF0F172A),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  slotLabel,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF034DA2),
                  ),
                ),
              ),
            ],
          ),

          // Line 2: Optional reason
          if (showReason) ...[
            const SizedBox(height: 6),
            Text(
              reason,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: const Color(0xFF64748B),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],

          const SizedBox(height: 12),

          // Line 3: Minimal Accept / Reject Actions
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isBusy ? null : () => _acceptRequest(visit),
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: Text(
                    'Accept',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isBusy ? null : () => _rejectRequest(visit),
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: Text(
                    'Reject',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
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

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.event_available_rounded,
                size: 32,
                color: Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'No pending booking requests',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _dateFilter == BookingDateFilter.all
                  ? 'New patient requests will appear here'
                  : 'No requests for selected date',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatSlotLabel(VisitRx visit) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final slotDt = visit.slotStart ?? DateTime.tryParse(visit.date);

    if (slotDt == null) return visit.date;

    final slotDay = DateTime(slotDt.year, slotDt.month, slotDt.day);
    String dayPrefix;
    if (slotDay == today) {
      dayPrefix = 'Today';
    } else if (slotDay == tomorrow) {
      dayPrefix = 'Tomorrow';
    } else {
      dayPrefix = DateFormat('d MMM').format(slotDt);
    }

    if (visit.slotStart != null) {
      final timeStr = DateFormat('h:mm a').format(visit.slotStart!);
      return '$dayPrefix · $timeStr';
    }
    return dayPrefix;
  }
}
