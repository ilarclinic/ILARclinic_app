import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/models/clinic_config_rx.dart';
import '../../data/models/sms_log_rx.dart';
import '../../providers/receptionist_providers.dart';
import '../breakpoints.dart';
import 'rx_ui.dart';

class SmsRecipient {
  final String patientId;
  final String patientName;
  final String phone;
  final String doctorName;
  final String date;
  final String? location;

  const SmsRecipient({
    required this.patientId,
    required this.patientName,
    required this.phone,
    required this.doctorName,
    required this.date,
    this.location,
  });
}

class SmsSendDialog extends ConsumerStatefulWidget {
  final List<SmsRecipient> recipients;
  final SmsKind kind;
  final String? initialTemplate;

  const SmsSendDialog({
    super.key,
    required this.recipients,
    required this.kind,
    this.initialTemplate,
  });

  static Future<void> show(
    BuildContext context, {
    required List<SmsRecipient> recipients,
    required SmsKind kind,
    String? initialTemplate,
  }) {
    if (recipients.isEmpty) return Future.value();
    if (RxBreakpoints.isPhone(context)) {
      return showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => SmsSendDialog(
          recipients: recipients,
          kind: kind,
          initialTemplate: initialTemplate,
        ),
      );
    }
    return showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: SmsSendDialog(
            recipients: recipients,
            kind: kind,
            initialTemplate: initialTemplate,
          ),
        ),
      ),
    );
  }

  @override
  ConsumerState<SmsSendDialog> createState() => _SmsSendDialogState();
}

class _SmsSendDialogState extends ConsumerState<SmsSendDialog> {
  int _currentIndex = 0;
  late TextEditingController _textCtrl;
  String _selectedTemplate = '';
  int _minutesLate = 30;

  @override
  void initState() {
    super.initState();
    _selectedTemplate = widget.initialTemplate ?? '';
    _textCtrl = TextEditingController();
    _rebuildMessageText();
  }

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  void _rebuildMessageText() {
    if (widget.recipients.isEmpty) return;
    final r = widget.recipients[_currentIndex];
    final configAsync = ref.read(clinicConfigStreamProvider);
    final clinicPhone = configAsync.value?.clinicInfo.phone ?? '+91 95660 24185';

    String template = _selectedTemplate;
    if (template.isEmpty) {
      template = configAsync.value?.defaultSmsTemplates.firstOrNull ??
          'ILAR Clinic: Dr. {doctorName} is running approximately {minutes} mins late. Call {clinicPhone}.';
      _selectedTemplate = template;
    }

    String filled = template
        .replaceAll('{patientName}', r.patientName)
        .replaceAll('{doctorName}', r.doctorName)
        .replaceAll('{date}', r.date)
        .replaceAll('{clinicPhone}', clinicPhone)
        .replaceAll('{minutes}', '$_minutesLate')
        .replaceAll('{location}', r.location ?? 'Main Clinic')
        .replaceAll('₹', 'Rs.');

    _textCtrl.text = filled;
  }

  bool get _hasNonAscii {
    for (int i = 0; i < _textCtrl.text.length; i++) {
      if (_textCtrl.text.codeUnitAt(i) > 127) return true;
    }
    return false;
  }

  int get _segmentCount {
    final len = _textCtrl.text.length;
    if (len == 0) return 0;
    final limit = _hasNonAscii ? 70 : 160;
    return (len / limit).ceil();
  }

  Future<void> _launchSms(String phone, String body) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final encoded = Uri.encodeComponent(body);
    final uri = Uri.parse('sms:$cleanPhone?body=$encoded');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _recordAndAdvance(SmsDeliveryState state) async {
    final r = widget.recipients[_currentIndex];
    final staff = await ref.read(staffRepositoryProvider).getCurrentStaff();

    await ref.read(smsLogRepositoryProvider).logSms(
          kind: widget.kind,
          patientId: r.patientId,
          phone: r.phone,
          text: _textCtrl.text,
          state: state,
          createdBy: staff.name,
        );

    if (_currentIndex + 1 < widget.recipients.length) {
      setState(() {
        _currentIndex++;
        _rebuildMessageText();
      });
    } else {
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All SMS messages processed'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.recipients[_currentIndex];
    final config = ref.watch(clinicConfigStreamProvider).value ?? const ClinicConfig();
    final isDesktopPlatform = defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;

    return Padding(
      padding: EdgeInsets.only(
        top: 24,
        left: 24,
        right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Send SMS (${_currentIndex + 1} of ${widget.recipients.length})',
                style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700, color: RxTokens.textDark),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: RxTokens.textMuted),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: RxTokens.lightBlueBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.person_rounded, size: 18, color: RxTokens.primaryBlue),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${r.patientName} (${r.phone}) — Dr. ${r.doctorName}',
                    style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w600, color: RxTokens.textDark),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Choose Template:',
            style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textLabel),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: config.defaultSmsTemplates.map((tmpl) {
              final isSelected = _selectedTemplate == tmpl;
              String shortLabel = 'Template';
              if (tmpl.contains('unavailable')) shortLabel = 'Doctor unavailable';
              if (tmpl.contains('running')) shortLabel = 'Doctor running late';
              if (tmpl.contains('procedure')) shortLabel = 'Procedure notice';
              if (tmpl.contains('confirmed')) shortLabel = 'Appointment confirm';

              return ChoiceChip(
                label: Text(
                  shortLabel,
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? Colors.white : RxTokens.textLabel,
                  ),
                ),
                selected: isSelected,
                selectedColor: RxTokens.primaryBlue,
                backgroundColor: RxTokens.inputFill,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                showCheckmark: false,
                onSelected: (_) {
                  setState(() {
                    _selectedTemplate = tmpl;
                    _rebuildMessageText();
                  });
                },
              );
            }).toList(),
          ),
          if (_selectedTemplate.contains('{minutes}')) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text('Minutes late: ', style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textLabel)),
                const SizedBox(width: 8),
                DropdownButton<int>(
                  value: _minutesLate,
                  items: [15, 30, 45, 60, 90].map((m) {
                    return DropdownMenuItem(value: m, child: Text('$m mins'));
                  }).toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _minutesLate = v;
                        _rebuildMessageText();
                      });
                    }
                  },
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          RxInputContainer(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: TextField(
              controller: _textCtrl,
              maxLines: 4,
              style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textDark),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Type or edit SMS text...',
                hintStyle: GoogleFonts.inter(fontSize: 14, color: RxTokens.textHint),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_textCtrl.text.length} chars · $_segmentCount segment(s)',
                style: GoogleFonts.firaCode(fontSize: 11, color: RxTokens.textMuted),
              ),
              if (_hasNonAscii)
                Text(
                  'Non-ASCII text detected (max 70/seg)',
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFD97706)),
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (isDesktopPlatform) ...[
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: RxTokens.inputFill,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 16, color: RxTokens.textDark),
                    label: Text('Copy Number', style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textDark)),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: r.phone));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Phone number copied')),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: RxTokens.inputFill,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.content_copy_rounded, size: 16, color: RxTokens.textDark),
                    label: Text('Copy Message', style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textDark)),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _textCtrl.text));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Message copied')),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ] else ...[
            SizedBox(
              width: double.infinity,
              child: RxPrimaryButton(
                label: 'Open in SMS app',
                icon: Icons.sms_rounded,
                onPressed: () => _launchSms(r.phone, _textCtrl.text),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => _recordAndAdvance(SmsDeliveryState.skipped),
                  child: Text(
                    'Skip',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: RxTokens.textMuted),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: RxPrimaryButton(
                  label: 'Mark Sent & Next',
                  onPressed: () => _recordAndAdvance(SmsDeliveryState.markedSent),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
