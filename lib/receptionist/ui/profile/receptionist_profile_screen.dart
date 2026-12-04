import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/providers/session_provider.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../data/models/bill_rx.dart';
import '../../data/models/clinic_config_rx.dart';
import '../../data/models/staff_rx.dart';
import '../../data/models/visit_rx.dart';
import '../../providers/receptionist_providers.dart';
import '../breakpoints.dart';
import '../shared/rx_formatters.dart';
import '../shared/rx_ui.dart';

class ReceptionistProfileScreen extends ConsumerStatefulWidget {
  const ReceptionistProfileScreen({super.key});

  @override
  ConsumerState<ReceptionistProfileScreen> createState() =>
      _ReceptionistProfileScreenState();
}

class _ReceptionistProfileScreenState
    extends ConsumerState<ReceptionistProfileScreen> {
  final _nameCtrl = TextEditingController();
  bool _hasUnsavedChanges = false;
  DateTime _reportDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final staff = ref.read(staffStreamProvider).value;
      if (staff != null) {
        _nameCtrl.text = staff.name;
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveStaffName() async {
    final staff = ref.read(staffStreamProvider).value;
    if (staff == null) return;
    if (_nameCtrl.text.trim().length < 2) return;

    await ref
        .read(staffRepositoryProvider)
        .updateStaff(staff.copyWith(name: _nameCtrl.text.trim()));

    setState(() => _hasUnsavedChanges = false);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Staff details updated')));
    }
  }

  Future<void> _updateSettings(StaffSettings newSettings) async {
    await ref.read(staffRepositoryProvider).updateSettings(newSettings);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Preferences saved')));
    }
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Log Out?',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
        content: Text(
          'Are you sure you want to log out of the receptionist session?',
          style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Stay',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: RxTokens.textMuted,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              ref.read(sessionProvider.notifier).signOut();
              context.go('/');
            },
            child: Text(
              'Log Out',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showClearDataDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Clear Local Test Data?',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
        content: Text(
          'This will wipe all in-memory patients, visits, bills, and surgeries. The app will restart completely empty.',
          style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
                color: RxTokens.textMuted,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () async {
              final nav = Navigator.of(ctx);
              final messenger = ScaffoldMessenger.of(context);
              await ref.read(patientsRepositoryProvider).clear();
              await ref.read(visitsRepositoryProvider).clear();
              await ref.read(billsRepositoryProvider).clear();
              await ref.read(surgeriesRepositoryProvider).clear();
              await ref.read(smsLogRepositoryProvider).clear();
              if (mounted) {
                nav.pop();
                messenger.showSnackBar(
                  const SnackBar(content: Text('Local test data cleared')),
                );
              }
            },
            child: Text(
              'Clear All',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _copyEndOfDaySummary(Map<String, dynamic> summary) {
    final text =
        '''
ILAR Clinic — End of Day Report (${summary['date']})
--------------------------------------------
Walk-ins Added: ${summary['walkIns']}
Online Check-ins: ${summary['onlineCheckIns']}
No-Shows: ${summary['noShows']}
Bills Created: ${summary['billsCount']}
Total Billed: Rs.${summary['totalBilled']}
Collected (Cash): Rs.${summary['cash']}
Collected (UPI): Rs.${summary['upi']}
Collected (Card): Rs.${summary['card']}
Total Collected: Rs.${summary['collected']}
Pending Collections: Rs.${summary['pending']}
Surgeries Needing Date: ${summary['surgeriesNeedingDate']}
--------------------------------------------
Generated by ${summary['staffName']} at ${RxFormatters.formatTime(DateTime.now())}
''';

    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('End of day report copied to clipboard')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final staff =
        ref.watch(staffStreamProvider).value ??
        const StaffRx(id: 'STAFF-001', name: 'Priya', phone: '+91 98765 43210');
    final config =
        ref.watch(clinicConfigStreamProvider).value ?? const ClinicConfig();
    final allVisits = ref.watch(visitsStreamProvider).value ?? [];
    final allBills = ref.watch(billsStreamProvider).value ?? [];
    final allSurgeries = ref.watch(surgeriesStreamProvider).value ?? [];

    final reportYMD = _reportDate.toIso8601String().split('T')[0];

    final dayVisits = allVisits.where((v) => v.date == reportYMD).toList();
    final walkIns = dayVisits
        .where((v) => v.source == VisitSource.walkin)
        .length;
    final onlineCheckIns = dayVisits
        .where(
          (v) =>
              v.source == VisitSource.online && v.status != VisitStatus.booked,
        )
        .length;
    final noShows = dayVisits
        .where((v) => v.status == VisitStatus.noShow)
        .length;

    final dayBills = allBills.where((b) => b.date == reportYMD).toList();
    double totalBilled = 0;
    double collected = 0;
    double cash = 0;
    double upi = 0;
    double card = 0;
    for (final b in dayBills) {
      totalBilled += b.totalAmount;
      if (b.isPaid) {
        collected += b.totalAmount;
        if (b.paymentMethod != null) {
          switch (b.paymentMethod!) {
            case PaymentMethod.cash:
              cash += b.totalAmount;
              break;
            case PaymentMethod.upi:
              upi += b.totalAmount;
              break;
            case PaymentMethod.card:
              card += b.totalAmount;
              break;
          }
        }
      }
    }
    final pending = totalBilled - collected;
    final surgeriesNeedingDate = allSurgeries
        .where((s) => s.isAwaitingDate)
        .length;

    final reportMap = {
      'date': reportYMD,
      'walkIns': walkIns,
      'onlineCheckIns': onlineCheckIns,
      'noShows': noShows,
      'billsCount': dayBills.length,
      'totalBilled': totalBilled.toStringAsFixed(2),
      'collected': collected.toStringAsFixed(2),
      'cash': cash.toStringAsFixed(2),
      'upi': upi.toStringAsFixed(2),
      'card': card.toStringAsFixed(2),
      'pending': pending.toStringAsFixed(2),
      'surgeriesNeedingDate': surgeriesNeedingDate,
      'staffName': staff.name,
    };

    final isDesktop = RxBreakpoints.isDesktop(context);

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldDiscard = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Discard changes?'),
            content: const Text(
              'You have unsaved changes. Do you want to leave anyway?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Stay'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Discard'),
              ),
            ],
          ),
        );
        if (shouldDiscard == true && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: RxTokens.canvasBg,
        appBar: RxBreakpoints.isPhone(context)
            ? AppBar(
                backgroundColor: Colors.white,
                elevation: 0,
                title: Text(
                  'Profile & Settings',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    color: RxTokens.textDark,
                    fontSize: 18,
                  ),
                ),
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back, color: RxTokens.textDark),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              )
            : null,
        body: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isDesktop ? 36 : 16,
            vertical: isDesktop ? 28 : 20,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RxPageHeader(
                    title: 'Profile',
                    subtitle:
                        'Session details, desk preferences and shift report',
                  ),
                  const SizedBox(height: 24),

                  // ── 1. Staff Profile ───────────────────────────────────────
                  RxCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Staff Profile',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: RxTokens.textDark,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Staff Name *',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: RxTokens.textLabel,
                          ),
                        ),
                        const SizedBox(height: 6),
                        RxInputContainer(
                          child: TextField(
                            controller: _nameCtrl,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: RxTokens.textDark,
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                vertical: 12,
                              ),
                            ),
                            onChanged: (val) {
                              setState(
                                () => _hasUnsavedChanges = val != staff.name,
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildReadOnlyRow('Role', staff.role),
                        _buildReadOnlyRow('Mobile', staff.phone),
                        _buildReadOnlyRow('Staff ID', staff.id),
                        if (_hasUnsavedChanges) ...[
                          const SizedBox(height: 16),
                          RxPrimaryButton(
                            label: 'Save Profile Changes',
                            onPressed: _saveStaffName,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ── 2. Desk Preferences ───────────────────────────────────
                  RxCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Desk Preferences',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: RxTokens.textDark,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Default Doctor for New Patients',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: RxTokens.textLabel,
                          ),
                        ),
                        const SizedBox(height: 6),
                        RxInputContainer(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 2,
                          ),
                          child: DropdownButtonFormField<String?>(
                            initialValue: staff.settings.defaultDoctorId,
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: RxTokens.textMuted,
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('Remember Last Used'),
                              ),
                              ...config.doctors.map(
                                (d) => DropdownMenuItem(
                                  value: d.id,
                                  child: Text(d.name),
                                ),
                              ),
                            ],
                            onChanged: (v) {
                              _updateSettings(
                                staff.settings.copyWith(defaultDoctorId: v),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 14),
                        SwitchListTile(
                          title: Text(
                            'Sound Alerts for New Online Bookings',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: RxTokens.textDark,
                            ),
                          ),
                          activeThumbColor: RxTokens.primaryBlue,
                          value: staff.settings.notifySound,
                          contentPadding: EdgeInsets.zero,
                          onChanged: (v) => _updateSettings(
                            staff.settings.copyWith(notifySound: v),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ── 3. Printing Preferences ───────────────────────────────
                  RxCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Printing Preferences',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: RxTokens.textDark,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Receipt / Bill Paper Size',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: RxTokens.textLabel,
                          ),
                        ),
                        const SizedBox(height: 8),
                        RxSegmentedControl<PaperSize>(
                          items: const [
                            PaperSize.a4,
                            PaperSize.a5,
                            PaperSize.receipt80mm,
                          ],
                          selectedItem: staff.settings.paperSize,
                          labelBuilder: (size) {
                            switch (size) {
                              case PaperSize.a4:
                                return 'A4 (Default)';
                              case PaperSize.a5:
                                return 'A5';
                              case PaperSize.receipt80mm:
                                return '80mm Roll';
                            }
                          },
                          onSelected: (size) {
                            _updateSettings(
                              staff.settings.copyWith(paperSize: size),
                            );
                          },
                        ),
                        const SizedBox(height: 14),
                        SwitchListTile(
                          title: Text(
                            'Include Clinic Logo on Prints',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: RxTokens.textDark,
                            ),
                          ),
                          activeThumbColor: RxTokens.primaryBlue,
                          value: staff.settings.includeLogo,
                          contentPadding: EdgeInsets.zero,
                          onChanged: (v) => _updateSettings(
                            staff.settings.copyWith(includeLogo: v),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ── 4. End of Day Report ──────────────────────────────────
                  RxCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Summary',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: RxTokens.textDark,
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () async {
                                final d = await showDatePicker(
                                  context: context,
                                  initialDate: _reportDate,
                                  firstDate: DateTime.now().subtract(
                                    const Duration(days: 90),
                                  ),
                                  lastDate: DateTime.now(),
                                );
                                if (d != null) setState(() => _reportDate = d);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: RxTokens.inputFill,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.calendar_month_rounded,
                                      size: 16,
                                      color: RxTokens.primaryBlue,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      RxFormatters.formatDateShort(_reportDate),
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: RxTokens.textDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: RxTokens.inputFill,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            children: [
                              _buildStatRow(
                                'Walk-in Patients Registered',
                                '$walkIns',
                              ),
                              _buildStatRow(
                                'Online Check-ins Completed',
                                '$onlineCheckIns',
                              ),
                              _buildStatRow('No-Shows Recorded', '$noShows'),
                              const Divider(
                                height: 18,
                                color: RxTokens.borderLight,
                              ),
                              _buildStatRow(
                                'Total Bills Generated',
                                '${dayBills.length}',
                              ),
                              _buildStatRow(
                                'Total Billed Amount',
                                RxFormatters.formatCurrency(totalBilled),
                              ),
                              _buildStatRow(
                                'Collected — Cash',
                                RxFormatters.formatCurrency(cash),
                              ),
                              _buildStatRow(
                                'Collected — UPI',
                                RxFormatters.formatCurrency(upi),
                              ),
                              _buildStatRow(
                                'Collected — Card',
                                RxFormatters.formatCurrency(card),
                              ),
                              _buildStatRow(
                                'Total Collected',
                                RxFormatters.formatCurrency(collected),
                                isBold: true,
                              ),
                              _buildStatRow(
                                'Pending Collections',
                                RxFormatters.formatCurrency(pending),
                                isBold: true,
                              ),
                              const Divider(
                                height: 18,
                                color: RxTokens.borderLight,
                              ),
                              _buildStatRow(
                                'Surgeries Needing Date',
                                '$surgeriesNeedingDate',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        RxPrimaryButton(
                          label: 'Copy Shift Summary',
                          icon: Icons.copy_rounded,
                          onPressed: () => _copyEndOfDaySummary(reportMap),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ── 5. Clinic Info ────────────────────────────────────────
                  RxCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Clinic Information (Read-only)',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: RxTokens.textDark,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const AppLogo(size: 40),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    config.clinicInfo.name,
                                    style: GoogleFonts.inter(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: RxTokens.textDark,
                                    ),
                                  ),
                                  Text(
                                    config.clinicInfo.phone,
                                    style: GoogleFonts.inter(
                                      fontSize: 13,
                                      color: RxTokens.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          config.clinicInfo.address,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: RxTokens.textMuted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Email: ${config.clinicInfo.email}',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: RxTokens.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ── 6. Session & Dev ──────────────────────────────────────
                  RxCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          leading: const Icon(
                            Icons.logout_rounded,
                            color: Color(0xFFDC2626),
                          ),
                          title: Text(
                            'Log Out Receptionist Session',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: const Color(0xFFDC2626),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          contentPadding: EdgeInsets.zero,
                          onTap: _showLogoutDialog,
                        ),
                        const Divider(height: 16, color: RxTokens.borderLight),
                        ListTile(
                          leading: const Icon(
                            Icons.delete_forever_rounded,
                            color: RxTokens.textMuted,
                          ),
                          title: Text(
                            'Clear Local In-Memory Data (Dev Reset)',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: RxTokens.textDark,
                            ),
                          ),
                          subtitle: Text(
                            'Wipes patients, queue, bills, and surgeries to start empty',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: RxTokens.textMuted,
                            ),
                          ),
                          contentPadding: EdgeInsets.zero,
                          onTap: _showClearDataDialog,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReadOnlyRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textMuted),
          ),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: RxTokens.textDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              color: isBold ? RxTokens.textDark : RxTokens.textMuted,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.firaCode(
              fontSize: 13.5,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: isBold ? RxTokens.primaryBlue : RxTokens.textDark,
            ),
          ),
        ],
      ),
    );
  }
}
