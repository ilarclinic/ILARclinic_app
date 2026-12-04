import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../providers/doctor_session_provider.dart';

class PromotionsScreen extends ConsumerStatefulWidget {
  const PromotionsScreen({super.key});

  @override
  ConsumerState<PromotionsScreen> createState() => _PromotionsScreenState();
}

class _PromotionsScreenState extends ConsumerState<PromotionsScreen> {
  String _selectedAudience = 'All Registered Patients';
  final List<String> _audiences = const [
    'All Registered Patients',
    'Ortho Patients (Over 45 yrs)',
    'Antenatal / Gynaecology Patients',
    'Patients visited in last 90 days',
  ];

  late String _selectedTemplateTitle;
  late final TextEditingController _messageCtrl;

  final List<Map<String, String>> _templates = const [
    {
      'title': 'Joint Health & BMD Screening Camp',
      'specialty': 'ortho',
      'body':
          'Dear {patientName}, ILAR Clinic is hosting a Free Bone Mineral Density (BMD) checkup and Arthritis Screening this Saturday. Consult with Dr. {doctorName}. Call {clinicPhone} to reserve your slot.',
    },
    {
      'title': 'Antenatal Nutrition & Care Tips',
      'specialty': 'gynae',
      'body':
          'Dear {patientName}, Stay well hydrated and ensure your daily intake of calcium and iron supplements. ILAR Clinic wishes you a safe pregnancy journey. Reach Dr. {doctorName} at {clinicPhone}.',
    },
    {
      'title': 'Preventive Joint Stiffness Advisory',
      'specialty': 'ortho',
      'body':
          'Dear {patientName}, Morning joint stiffness can be managed with gentle physiotherapy and prescribed exercises. For follow-ups or queries, visit Dr. {doctorName} at ILAR Clinic ({clinicPhone}).',
    },
    {
      'title': 'Postnatal & Infant Wellness Checkup',
      'specialty': 'gynae',
      'body':
          'Dear {patientName}, Friendly reminder for your postnatal wellness review and comprehensive infant growth milestone checkup with Dr. {doctorName} at ILAR Clinic ({clinicPhone}).',
    },
  ];

  final List<Map<String, String>> _broadcastHistory = [
    {
      'title': 'World Arthritis Day Free Checkup',
      'audience': 'Ortho Patients (Over 45 yrs)',
      'date': '24 Oct 2026',
      'sentCount': '142 patients',
      'status': 'Delivered',
    },
    {
      'title': 'Pre-natal Yoga & Wellness Workshop',
      'audience': 'Antenatal / Gynaecology Patients',
      'date': '12 Oct 2026',
      'sentCount': '88 patients',
      'status': 'Delivered',
    },
  ];

  @override
  void initState() {
    super.initState();
    final doctor = ref.read(doctorSessionProvider);
    final initialTpl = _templates.firstWhere(
      (t) => t['specialty'] == doctor.specialtyGroup,
      orElse: () => _templates.first,
    );
    _selectedTemplateTitle = initialTpl['title']!;
    _messageCtrl = TextEditingController(text: initialTpl['body']);
  }

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  void _onSelectTemplate(Map<String, String> tpl) {
    setState(() {
      _selectedTemplateTitle = tpl['title']!;
      _messageCtrl.text = tpl['body']!;
    });
  }

  void _dispatchBroadcast(String doctorName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Confirm Broadcast',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: RxTokens.textDark),
        ),
        content: Text(
          'Are you sure you want to send this broadcast to "$_selectedAudience"?\n\nEstimated reach: 65 - 150 patients.',
          style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textSubtle, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: RxTokens.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _broadcastHistory.insert(0, {
                  'title': _selectedTemplateTitle,
                  'audience': _selectedAudience,
                  'date': 'Today',
                  'sentCount': '96 patients',
                  'status': 'Delivered',
                });
              });
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Broadcast queued and dispatched successfully!'),
                  backgroundColor: Color(0xFF10B981),
                ),
              );
            },
            child: const Text('Send Broadcast'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doctor = ref.watch(doctorSessionProvider);
    final isPhone = RxBreakpoints.isPhone(context);

    // Compute preview
    final previewText = _messageCtrl.text
        .replaceAll('{patientName}', 'Rahul Sharma')
        .replaceAll('{doctorName}', doctor.name.replaceAll('Dr. ', ''))
        .replaceAll('{clinicPhone}', '98400 12345');

    return Scaffold(
      backgroundColor: RxTokens.canvasColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isPhone ? 16 : 24,
            vertical: 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Text(
                'Patient Broadcasts & Health Advisories',
                style: GoogleFonts.inter(
                  fontSize: isPhone ? 22 : 26,
                  fontWeight: FontWeight.w700,
                  color: RxTokens.textDark,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Send pre-approved preventive care advisories and camp announcements',
                style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textSubtle),
              ),
              const SizedBox(height: 20),

              // Layout: Main Composer + Side Preview & History
              LayoutBuilder(
                builder: (context, constraints) {
                  final isDesktop = constraints.maxWidth > 900;
                  if (!isDesktop) {
                    return Column(
                      children: [
                        _buildComposer(doctor.name),
                        const SizedBox(height: 20),
                        _buildLivePreview(previewText, doctor.name),
                        const SizedBox(height: 20),
                        _buildHistory(),
                      ],
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 6,
                        child: _buildComposer(doctor.name),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 4,
                        child: Column(
                          children: [
                            _buildLivePreview(previewText, doctor.name),
                            const SizedBox(height: 20),
                            _buildHistory(),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildComposer(String doctorName) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Audience Picker
        RxCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '1. Target Patient Cohort',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: RxTokens.textDark,
                ),
              ),
              const SizedBox(height: 12),
              RxInputContainer(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedAudience,
                    isExpanded: true,
                    items: _audiences.map((aud) {
                      return DropdownMenuItem(value: aud, child: Text(aud));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedAudience = val);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Template Picker & Editor
        RxCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '2. Select Campaign Template',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: RxTokens.textDark,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _templates.map((tpl) {
                  final isSelected = _selectedTemplateTitle == tpl['title'];
                  return ChoiceChip(
                    label: Text(
                      tpl['title']!,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected ? Colors.white : RxTokens.textDark,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: RxTokens.primary,
                    backgroundColor: Colors.white,
                    showCheckmark: false,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: isSelected ? RxTokens.primary : RxTokens.inputBorder,
                      ),
                    ),
                    onSelected: (_) => _onSelectTemplate(tpl),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              Text(
                'Message Content (SMS / WhatsApp)',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: RxTokens.textDark,
                ),
              ),
              const SizedBox(height: 6),
              RxInputContainer(
                child: TextField(
                  controller: _messageCtrl,
                  maxLines: 5,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Type your message...',
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Available dynamic placeholders: {patientName}, {doctorName}, {clinicPhone}',
                style: GoogleFonts.inter(fontSize: 11, color: RxTokens.textSubtle),
              ),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerRight,
                child: RxPrimaryButton(
                  label: 'Send Broadcast',
                  icon: Icons.send_outlined,
                  onPressed: () => _dispatchBroadcast(doctorName),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLivePreview(String previewText, String doctorName) {
    return RxCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.phone_android, size: 18, color: RxTokens.primary),
              const SizedBox(width: 8),
              Text(
                'Live Device Preview',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: RxTokens.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: RxTokens.inputBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'SMS · ILAR-CLINIC',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: RxTokens.primary,
                      ),
                    ),
                    Text(
                      'Now',
                      style: GoogleFonts.inter(fontSize: 10, color: RxTokens.textSubtle),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  previewText,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: RxTokens.textDark,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistory() {
    return RxCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history, size: 18, color: RxTokens.primary),
              const SizedBox(width: 8),
              Text(
                'Recent Broadcasts',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: RxTokens.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ..._broadcastHistory.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: RxTokens.inputBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['title']!,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: RxTokens.textDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${item['audience']} · ${item['sentCount']}',
                            style: GoogleFonts.inter(fontSize: 11, color: RxTokens.textSubtle),
                          ),
                          Text(
                            item['date']!,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF10B981),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }
}

