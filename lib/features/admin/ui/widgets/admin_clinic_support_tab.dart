import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/models/clinic_info_config.dart';
import '../../../../core/providers/clinic_live_config_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../services/admin_operations_service.dart';

/// Admin tab for managing Clinic Email, WhatsApp, Call Desk, and Support info in real time.
class AdminClinicSupportTab extends ConsumerStatefulWidget {
  final void Function(String action, String target) onAudit;

  const AdminClinicSupportTab({super.key, required this.onAudit});

  @override
  ConsumerState<AdminClinicSupportTab> createState() =>
      _AdminClinicSupportTabState();
}

class _AdminClinicSupportTabState extends ConsumerState<AdminClinicSupportTab> {
  final _emailCtrl = TextEditingController();
  final _whatsappCtrl = TextEditingController();
  final _callDeskCtrl = TextEditingController();
  final _altDeskCtrl = TextEditingController();
  final _timingsCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  final _supportNoteCtrl = TextEditingController();

  bool _showWhatsapp = true;
  bool _showCallDesk = true;
  bool _initialized = false;
  bool _isSaving = false;

  void _populate(ClinicInfoConfig info) {
    _emailCtrl.text = info.clinicEmail;
    _whatsappCtrl.text = info.whatsappPhone;
    _callDeskCtrl.text = info.receptionPhone;
    _altDeskCtrl.text = info.altReceptionPhone;
    _timingsCtrl.text = info.timings;
    _addressCtrl.text = info.address;
    _websiteCtrl.text = info.websiteUrl;
    _supportNoteCtrl.text = info.supportNote;
    _showWhatsapp = info.showWhatsappSupport;
    _showCallDesk = info.showCallDesk;
    _initialized = true;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _whatsappCtrl.dispose();
    _callDeskCtrl.dispose();
    _altDeskCtrl.dispose();
    _timingsCtrl.dispose();
    _addressCtrl.dispose();
    _websiteCtrl.dispose();
    _supportNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    final updated = ClinicInfoConfig(
      clinicEmail: _emailCtrl.text.trim(),
      whatsappPhone: _whatsappCtrl.text.trim(),
      receptionPhone: _callDeskCtrl.text.trim(),
      altReceptionPhone: _altDeskCtrl.text.trim(),
      timings: _timingsCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      websiteUrl: _websiteCtrl.text.trim(),
      supportNote: _supportNoteCtrl.text.trim(),
      showWhatsappSupport: _showWhatsapp,
      showCallDesk: _showCallDesk,
    );

    try {
      await AdminOperationsService().saveClinicInfo(updated);
      widget.onAudit('Updated Clinic & Support', updated.clinicEmail);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppColors.primary,
            content: Text('Clinic contact & support updated in real time!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Failed to update clinic info: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncInfo = ref.watch(clinicInfoStreamProvider);
    final liveInfo = asyncInfo.valueOrNull ?? const ClinicInfoConfig();
    if (!_initialized) {
      _populate(liveInfo);
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFBFDBFE)),
          ),
          child: Row(
            children: [
              const Icon(Icons.sync_rounded, color: AppColors.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Changes here sync live to Patient Help & Support, About Clinic, and Legal Contact cards.',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _field('Official Clinic Email', _emailCtrl, Icons.email_outlined,
            TextInputType.emailAddress),
        _field('WhatsApp Support Number', _whatsappCtrl,
            Icons.chat_bubble_outline_rounded, TextInputType.phone),
        _field('Call Desk Primary Number', _callDeskCtrl,
            Icons.phone_in_talk_outlined, TextInputType.phone),
        _field('Alternate Reception Number', _altDeskCtrl,
            Icons.support_agent_outlined, TextInputType.phone),
        _field('Clinic Website URL', _websiteCtrl, Icons.language_rounded,
            TextInputType.url),
        _field('Operating Timings', _timingsCtrl, Icons.access_time_rounded,
            TextInputType.multiline,
            maxLines: 2),
        _field('Clinic Address', _addressCtrl, Icons.location_on_outlined,
            TextInputType.multiline,
            maxLines: 2),
        _field('Support Banner Message', _supportNoteCtrl,
            Icons.campaign_outlined, TextInputType.multiline,
            maxLines: 2),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Show Call Desk Button', style: AppTextStyles.body),
          value: _showCallDesk,
          activeThumbColor: AppColors.primary,
          onChanged: (v) => setState(() => _showCallDesk = v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Show WhatsApp Button', style: AppTextStyles.body),
          value: _showWhatsapp,
          activeThumbColor: AppColors.primary,
          onChanged: (v) => setState(() => _showWhatsapp = v),
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: _isSaving ? 'Saving...' : 'Save & Sync Live',
          onPressed: _isSaving ? null : _save,
        ),
        const SizedBox(height: 30),
      ],
    );
  }

  Widget _field(
    String label,
    TextEditingController ctrl,
    IconData icon,
    TextInputType keyboardType, {
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: ctrl,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 19, color: AppColors.primary),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.cardBorder),
          ),
        ),
      ),
    );
  }
}
