import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../receptionist/data/models/patient_rx.dart';
import '../../../../receptionist/providers/receptionist_providers.dart';
import '../../services/admin_operations_service.dart';

/// Admin tab to search all patients and permanently delete a patient & all
/// linked records from Firebase + the app.
class AdminPatientsTab extends ConsumerStatefulWidget {
  final void Function(String action, String target) onAudit;

  const AdminPatientsTab({super.key, required this.onAudit});

  @override
  ConsumerState<AdminPatientsTab> createState() => _AdminPatientsTabState();
}

class _AdminPatientsTabState extends ConsumerState<AdminPatientsTab> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _isDeleting = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmAndDeletePatient(PatientRx patient) async {
    final confirmCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Permanently Delete Patient?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This will permanently delete ${patient.name} (${patient.phone}) and ALL linked appointments, visits, prescriptions, bills, notifications, and FCM tokens from Firebase.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              const Text(
                'Type DELETE to confirm:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: confirmCtrl,
                onChanged: (_) => setDlg(() {}),
                decoration: const InputDecoration(
                  hintText: 'DELETE',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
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
              onPressed: confirmCtrl.text.trim().toUpperCase() == 'DELETE'
                  ? () => Navigator.pop(ctx, true)
                  : null,
              child: const Text('Delete Forever'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isDeleting = true);
    try {
      final count =
          await AdminOperationsService().deletePatientCompletely(patient);
      widget.onAudit(
        'Deleted Patient ($count docs)',
        '${patient.name} (${patient.phone})',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(
              'Deleted ${patient.name} and $count Firebase records.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Delete failed: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final patients = ref.watch(patientsStreamProvider).value ?? const [];
    final filtered = patients.where((p) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return p.name.toLowerCase().contains(q) ||
          p.phone.toLowerCase().contains(q) ||
          p.id.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v.trim()),
            decoration: InputDecoration(
              hintText: 'Search patient by name, phone, or ID...',
              prefixIcon: const Icon(Icons.search_rounded),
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
        if (_isDeleting) const LinearProgressIndicator(),
        Expanded(
          child: filtered.isEmpty
              ? const Center(child: Text('No patients found.'))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final pt = filtered[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: AppColors.cardBorder),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              AppColors.primary.withValues(alpha: 0.1),
                          child: Text(
                            pt.name.isNotEmpty
                                ? pt.name[0].toUpperCase()
                                : 'P',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        title: Text(
                          pt.name,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${pt.phone} · ${pt.ageValue} ${pt.ageUnit.name} · ${pt.gender.name}\nID: ${pt.id}',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                        isThreeLine: true,
                        trailing: IconButton(
                          tooltip: 'Delete Patient Completely',
                          icon: const Icon(
                            Icons.delete_forever_rounded,
                            color: AppColors.error,
                          ),
                          onPressed: _isDeleting
                              ? null
                              : () => _confirmAndDeletePatient(pt),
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
