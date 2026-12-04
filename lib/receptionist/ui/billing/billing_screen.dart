import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/models/bill_rx.dart';
import '../../data/models/clinic_config_rx.dart';
import '../../data/models/patient_rx.dart';
import '../../data/models/sms_log_rx.dart';
import '../../data/models/staff_rx.dart';
import '../../providers/billing_provider.dart';
import '../../providers/billing_service.dart';
import '../../providers/receptionist_providers.dart';
import '../breakpoints.dart';
import '../shared/rx_formatters.dart';
import '../shared/rx_ui.dart';
import '../shared/sms_send_dialog.dart';
import 'bill_print_service.dart';
import 'billing_controller.dart';
import '../../../doctor/services/doctor_billing_service.dart';

class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({super.key});

  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends ConsumerState<BillingScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openCreateBillSheet() {
    final isPhone = RxBreakpoints.isPhone(context);
    if (isPhone) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => const _CreateBillEditor(),
      );
    } else {
      showDialog(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.white,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760),
            child: const _CreateBillEditor(),
          ),
        ),
      );
    }
  }

  void _showMarkAsPaidDialog(BillRx bill) {
    PaymentMethod selectedMethod = PaymentMethod.upi;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Record Payment',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: RxTokens.textDark,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Collect payment for ${bill.patientName} (${bill.id}).',
                style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: RxTokens.inputFill,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Due:',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: RxTokens.textLabel,
                      ),
                    ),
                    Text(
                      RxFormatters.formatCurrency(bill.totalAmount),
                      style: GoogleFonts.firaCode(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: RxTokens.primaryBlue,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Payment Method *',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: RxTokens.textLabel,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _buildPaymentMethodChip('Cash', PaymentMethod.cash, selectedMethod, (m) {
                    setDlgState(() => selectedMethod = m);
                  }),
                  const SizedBox(width: 8),
                  _buildPaymentMethodChip('UPI', PaymentMethod.upi, selectedMethod, (m) {
                    setDlgState(() => selectedMethod = m);
                  }),
                  const SizedBox(width: 8),
                  _buildPaymentMethodChip('Card', PaymentMethod.card, selectedMethod, (m) {
                    setDlgState(() => selectedMethod = m);
                  }),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: RxTokens.textMuted),
              ),
            ),
            RxPrimaryButton(
              label: 'Confirm Paid',
              icon: Icons.check_circle_outline_rounded,
              height: 42,
              onPressed: () async {
                final nav = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                await ref.read(billingControllerProvider.notifier).markAsPaid(bill.id, selectedMethod);
                if (mounted) {
                  nav.pop();
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Payment recorded! Bill is locked.')),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMethodChip(
    String label,
    PaymentMethod method,
    PaymentMethod current,
    ValueChanged<PaymentMethod> onSelected,
  ) {
    final isSelected = method == current;
    return Expanded(
      child: GestureDetector(
        onTap: () => onSelected(method),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? RxTokens.primaryBlue : RxTokens.inputFill,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? Colors.white : RxTokens.textLabel,
            ),
          ),
        ),
      ),
    );
  }

  void _sendBillSms(BillRx bill) {
    final billingProv = ref.read(billingProvider);
    final smsText = billingProv.formatSmsReceipt(bill);

    SmsSendDialog.show(
      context,
      recipients: [
        SmsRecipient(
          patientId: bill.patientId,
          patientName: bill.patientName,
          phone: bill.patientPhone,
          doctorName: bill.doctorName,
          date: RxFormatters.formatDateShort(DateTime.tryParse(bill.date) ?? DateTime.now()),
        ),
      ],
      kind: SmsKind.bill,
      initialTemplate: smsText,
    );
  }

  void _printBill(BillRx bill) async {
    final config = ref.read(clinicConfigStreamProvider).value ?? const ClinicConfig();
    final staff = ref.read(staffStreamProvider).value ?? const StaffRx(id: '', name: '', phone: '');
    await BillPrintService.printBill(
      bill: bill,
      config: config,
      settings: staff.settings,
    );
  }

  @override
  Widget build(BuildContext context) {
    final billingState = ref.watch(billingControllerProvider);
    final allBills = ref.watch(billsStreamProvider).value ?? [];
    final ctrl = ref.read(billingControllerProvider.notifier);

    final filteredBills = ctrl.sortAndFilterBills(allBills);
    final isDesktop = RxBreakpoints.isDesktop(context);

    BillRx? selectedBill;
    if (billingState.selectedBillId != null) {
      selectedBill = filteredBills.where((b) => b.id == billingState.selectedBillId).firstOrNull;
    }
    selectedBill ??= filteredBills.firstOrNull;

    return Container(
      color: RxTokens.canvasBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header & Minimal Filter Controls ──────────────────────────────
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 36 : 16,
              vertical: isDesktop ? 24 : 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RxPageHeader(
                  title: 'Billing',
                  subtitle: 'Manage invoices, receipts and payments',
                  trailing: isDesktop
                      ? RxPrimaryButton(
                          label: 'Create Bill',
                          icon: Icons.add_rounded,
                          height: 42,
                          onPressed: _openCreateBillSheet,
                        )
                      : IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: RxTokens.primaryBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.all(10),
                          ),
                          icon: const Icon(Icons.add_rounded, size: 22),
                          tooltip: 'Create Bill',
                          onPressed: _openCreateBillSheet,
                        ),
                ),
                const SizedBox(height: 18),

                // 3 Options: Search, Calendar, and Create Bill
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 650;

                    final calendarBtn = Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      elevation: 0,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: billingState.selectedDate,
                            firstDate: DateTime.now().subtract(const Duration(days: 90)),
                            lastDate: DateTime.now().add(const Duration(days: 90)),
                          );
                          if (picked != null) ctrl.setDate(picked);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: RxTokens.cardShadow,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.calendar_month_rounded, size: 18, color: RxTokens.primaryBlue),
                              const SizedBox(width: 8),
                              Text(
                                RxFormatters.formatDateShort(billingState.selectedDate),
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: RxTokens.textDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );

                    final searchField = RxInputContainer(
                      child: Row(
                        children: [
                          const Icon(Icons.search_rounded, size: 20, color: RxTokens.textHint),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textDark),
                              decoration: InputDecoration(
                                hintText: 'Search bill ID, patient or phone...',
                                hintStyle: GoogleFonts.inter(fontSize: 14, color: RxTokens.textHint),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              onChanged: (val) => ctrl.setSearchQuery(val),
                            ),
                          ),
                          if (billingState.searchQuery.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18, color: RxTokens.textMuted),
                              onPressed: () {
                                _searchCtrl.clear();
                                ctrl.setSearchQuery('');
                              },
                            ),
                        ],
                      ),
                    );

                    final mobileCreateBtn = RxPrimaryButton(
                      label: 'Create Bill',
                      icon: Icons.add_rounded,
                      height: 42,
                      onPressed: _openCreateBillSheet,
                    );

                    if (isNarrow) {
                      return Column(
                        children: [
                          searchField,
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(child: calendarBtn),
                              const SizedBox(width: 10),
                              mobileCreateBtn,
                            ],
                          ),
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(child: searchField),
                        const SizedBox(width: 12),
                        calendarBtn,
                        if (!isDesktop) ...[
                          const SizedBox(width: 12),
                          mobileCreateBtn,
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

          // ── Main Content Area ─────────────────────────────────────────────
          Expanded(
            child: filteredBills.isEmpty
                ? _buildEmptyState()
                : (isDesktop
                    ? _buildTwoPaneLayout(filteredBills, selectedBill)
                    : _buildSingleListLayout(filteredBills)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: RxTokens.inputFill,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.receipt_long_outlined, size: 48, color: RxTokens.textMuted),
          ),
          const SizedBox(height: 16),
          Text(
            'No bills for this date',
            style: GoogleFonts.inter(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: RxTokens.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Tap "Create Bill" to itemize clinic services.',
            style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
          ),
          const SizedBox(height: 20),
          RxPrimaryButton(
            label: 'Create Bill Now',
            icon: Icons.add_rounded,
            onPressed: _openCreateBillSheet,
          ),
        ],
      ),
    );
  }

  Widget _buildSingleListLayout(List<BillRx> bills) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: bills.length,
      itemBuilder: (context, idx) {
        final bill = bills[idx];
        return _ModernBillCard(
          bill: bill,
          isSelected: false,
          onTap: () => _showBillDetailBottomSheet(context, bill),
          onMarkAsPaid: () => _showMarkAsPaidDialog(bill),
          onPrint: () => _printBill(bill),
          onSendSms: () => _sendBillSms(bill),
        );
      },
    );
  }

  void _showBillDetailBottomSheet(BuildContext context, BillRx bill) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollCtrl) => SingleChildScrollView(
          controller: scrollCtrl,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: _ModernBillDetailPanel(
              bill: bill,
              onMarkAsPaid: () => _showMarkAsPaidDialog(bill),
              onPrint: () => _printBill(bill),
              onSendSms: () => _sendBillSms(bill),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTwoPaneLayout(List<BillRx> bills, BillRx? selected) {
    return Padding(
      padding: const EdgeInsets.only(left: 36, right: 36, bottom: 28),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left Pane: Invoices List
          Expanded(
            flex: 5,
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: bills.length,
              itemBuilder: (context, idx) {
                final b = bills[idx];
                final isSel = selected?.id == b.id;
                return _ModernBillCard(
                  bill: b,
                  isSelected: isSel,
                  onTap: () {
                    ref.read(billingControllerProvider.notifier).selectBill(b.id);
                  },
                  onMarkAsPaid: () => _showMarkAsPaidDialog(b),
                  onPrint: () => _printBill(b),
                  onSendSms: () => _sendBillSms(b),
                );
              },
            ),
          ),
          const SizedBox(width: 24),

          // Right Pane: Detail Panel
          Expanded(
            flex: 6,
            child: selected == null
                ? RxCard(
                    child: Center(
                      child: Text(
                        'Select a bill to view particulars',
                        style: GoogleFonts.inter(fontSize: 14, color: RxTokens.textMuted),
                      ),
                    ),
                  )
                : RxCard(
                    padding: const EdgeInsets.all(24),
                    child: _ModernBillDetailPanel(
                      bill: selected,
                      onMarkAsPaid: () => _showMarkAsPaidDialog(selected),
                      onPrint: () => _printBill(selected),
                      onSendSms: () => _sendBillSms(selected),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ModernBillCard extends StatelessWidget {
  final BillRx bill;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onMarkAsPaid;
  final VoidCallback onPrint;
  final VoidCallback onSendSms;

  const _ModernBillCard({
    required this.bill,
    required this.isSelected,
    required this.onTap,
    required this.onMarkAsPaid,
    required this.onPrint,
    required this.onSendSms,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isSelected ? RxTokens.lightBlueBg : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? RxTokens.primaryBlue : Colors.transparent,
          width: isSelected ? 1.5 : 0,
        ),
        boxShadow: RxTokens.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isSelected ? RxTokens.primaryBlue : RxTokens.softBluePill,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        bill.id,
                        style: GoogleFonts.firaCode(
                          fontWeight: FontWeight.w700,
                          color: isSelected ? Colors.white : RxTokens.primaryBlue,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    _buildPaymentStatusBadge(bill),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: isSelected ? RxTokens.primaryBlue : RxTokens.softBluePill,
                      child: Text(
                        bill.patientName.isNotEmpty ? bill.patientName[0].toUpperCase() : 'P',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: isSelected ? Colors.white : RxTokens.primaryBlue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bill.patientName,
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: RxTokens.textDark,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${RxFormatters.formatPhone(bill.patientPhone)} · Dr. ${bill.doctorName}',
                            style: GoogleFonts.inter(fontSize: 12.5, color: RxTokens.textMuted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        bill.items.map((i) => i.name).join(', '),
                        style: GoogleFonts.inter(fontSize: 12, color: RxTokens.textLabel),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      RxFormatters.formatCurrency(bill.totalAmount),
                      style: GoogleFonts.firaCode(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: RxTokens.primaryBlue,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentStatusBadge(BillRx bill) {
    if (bill.isPendingReview) {
      return const RxStatusBadge(
        label: 'AWAITING REVIEW',
        bgColor: Color(0xFFFEF3C7),
        textColor: Color(0xFFB45309),
      );
    }
    if (bill.isRejected) {
      return const RxStatusBadge(
        label: 'REJECTED',
        bgColor: Color(0xFFFEE2E2),
        textColor: Color(0xFFDC2626),
      );
    }
    if (bill.isPaid) {
      final mStr = bill.paymentMethod != null ? ' · ${bill.paymentMethod!.name.toUpperCase()}' : '';
      return RxStatusBadge(
        label: 'PAID$mStr',
        bgColor: const Color(0xFFDCFCE7),
        textColor: const Color(0xFF15803D),
      );
    }
    return const RxStatusBadge(
      label: 'PENDING',
      bgColor: Color(0xFFFEF3C7),
      textColor: Color(0xFFB45309),
    );
  }
}

class _ModernBillDetailPanel extends StatelessWidget {
  final BillRx bill;
  final VoidCallback onMarkAsPaid;
  final VoidCallback onPrint;
  final VoidCallback onSendSms;

  const _ModernBillDetailPanel({
    required this.bill,
    required this.onMarkAsPaid,
    required this.onPrint,
    required this.onSendSms,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Invoice & Receipt',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: RxTokens.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${bill.id} · ${bill.date}',
                  style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textMuted),
                ),
              ],
            ),
            _buildPaymentBadge(bill),
          ],
        ),
        const SizedBox(height: 20),

        // Patient Box
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: RxTokens.inputFill,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: RxTokens.primaryBlue,
                child: Text(
                  bill.patientName.isNotEmpty ? bill.patientName[0].toUpperCase() : 'P',
                  style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bill.patientName,
                      style: GoogleFonts.inter(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: RxTokens.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${RxFormatters.formatPhone(bill.patientPhone)} · Dr. ${bill.doctorName}',
                      style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Items Breakdown
        Text(
          'Particulars & Line Items',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: RxTokens.borderLight),
          ),
          child: Column(
            children: [
              ...bill.items.map((it) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              it.name,
                              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: RxTokens.textDark),
                            ),
                            Text(
                              it.category.name.toUpperCase(),
                              style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w600, color: RxTokens.textMuted),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        RxFormatters.formatCurrency(it.amount),
                        style: GoogleFonts.firaCode(fontSize: 14, fontWeight: FontWeight.w600, color: RxTokens.textDark),
                      ),
                    ],
                  ),
                );
              }),
              const Divider(height: 20, color: RxTokens.borderLight),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'TOTAL DUE',
                    style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w800, color: RxTokens.textDark),
                  ),
                  Text(
                    RxFormatters.formatCurrency(bill.totalAmount),
                    style: GoogleFonts.firaCode(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: RxTokens.primaryBlue,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Action Buttons
        if (bill.isPendingReview) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              children: [
                const Icon(Icons.hourglass_top_rounded, color: Color(0xFFB45309), size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Awaiting Doctor Review',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF92400E),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Dr. ${bill.doctorName} must approve this bill before it can be collected, stored in patient details, or sent to the patient.',
                        style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFFB45309)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ] else if (bill.isRejected) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFCA5A5)),
            ),
            child: Row(
              children: [
                const Icon(Icons.cancel_outlined, color: Color(0xFFDC2626), size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bill Rejected by Doctor',
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF991B1B),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Reason: "${bill.rejectionReason ?? 'No reason provided'}". Please verify charges with the doctor.',
                        style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFFB91C1C)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          Row(
            children: [
              if (bill.isPending) ...[
                RxPrimaryButton(
                  label: 'Mark as Paid',
                  icon: Icons.check_circle_outline_rounded,
                  height: 42,
                  onPressed: onMarkAsPaid,
                ),
                const SizedBox(width: 10),
              ],
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RxTokens.inputFill,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.print_outlined, size: 18, color: RxTokens.textDark),
                label: Text(
                  'Print Receipt',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textDark),
                ),
                onPressed: onPrint,
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: RxTokens.inputFill,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.sms_outlined, size: 18, color: RxTokens.textDark),
                label: Text(
                  'Send SMS',
                  style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textDark),
                ),
                onPressed: onSendSms,
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildPaymentBadge(BillRx bill) {
    if (bill.isPendingReview) {
      return const RxStatusBadge(
        label: 'AWAITING REVIEW',
        bgColor: Color(0xFFFEF3C7),
        textColor: Color(0xFFB45309),
      );
    }
    if (bill.isRejected) {
      return const RxStatusBadge(
        label: 'REJECTED',
        bgColor: Color(0xFFFEE2E2),
        textColor: Color(0xFFDC2626),
      );
    }
    if (bill.isPaid) {
      final mStr = bill.paymentMethod != null ? ' · ${bill.paymentMethod!.name.toUpperCase()}' : '';
      return RxStatusBadge(
        label: 'PAID$mStr',
        bgColor: const Color(0xFFDCFCE7),
        textColor: const Color(0xFF15803D),
      );
    }
    return const RxStatusBadge(
      label: 'PENDING',
      bgColor: Color(0xFFFEF3C7),
      textColor: Color(0xFFB45309),
    );
  }
}

/// Modern Create Bill Editor Sheet / Dialog
class _CreateBillEditor extends ConsumerStatefulWidget {
  const _CreateBillEditor();

  @override
  ConsumerState<_CreateBillEditor> createState() => _CreateBillEditorState();
}

class _CreateBillEditorState extends ConsumerState<_CreateBillEditor> {
  PatientRx? _selectedPatient;
  String? _selectedDoctorId;
  final List<BillLineItem> _items = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final config = ref.read(clinicConfigStreamProvider).value;
      if (config != null && config.doctors.isNotEmpty) {
        setState(() {
          _selectedDoctorId = config.doctors.first.id;
        });
      }
    });
  }

  void _addItem(BillCategory cat, String name, double amount) {
    setState(() {
      _items.add(
        BillLineItem(
          id: 'ITEM_${DateTime.now().millisecondsSinceEpoch}_${_items.length}',
          category: cat,
          name: name,
          amount: amount,
          isCustom: cat == BillCategory.others,
        ),
      );
    });
  }

  double get _totalAmount {
    double sum = 0;
    for (final it in _items) {
      sum += it.amount;
    }
    return double.parse(sum.toStringAsFixed(2));
  }

  Future<void> _saveBill() async {
    if (_selectedPatient == null || _selectedDoctorId == null || _items.isEmpty) return;

    final config = ref.read(clinicConfigStreamProvider).value ?? const ClinicConfig();
    final doc = config.doctors.firstWhere((d) => d.id == _selectedDoctorId, orElse: () => config.doctors.first);
    final todayYMD = DateTime.now().toIso8601String().split('T')[0];

    final billingService = ref.read(billingServiceProvider);
    final billId = await billingService.generateNextBillId(todayYMD);

    final newBill = BillRx(
      id: billId,
      patientId: _selectedPatient!.id,
      patientName: _selectedPatient!.name,
      patientPhone: _selectedPatient!.phone,
      doctorName: doc.name,
      doctorSpecialty: doc.specialty,
      date: todayYMD,
      items: List.from(_items),
      totalAmount: _totalAmount,
      paymentStatus: PaymentStatus.pending,
      isPreConsultation: false,
      isSeenByReceptionist: true,
      createdAt: DateTime.now(),
      createdByRole: 'receptionist',
      billSource: 'receptionist_created',
      reviewStatus: 'pending_review',
      storedInPatient: false,
    );

    await billingService.createBill(newBill);
    await ref.read(doctorBillingServiceProvider).sendBillForDoctorReview(bill: newBill);

    if (_items.any((i) => i.category == BillCategory.registration)) {
      await ref.read(patientsRepositoryProvider).markRegistrationFeeBilled(_selectedPatient!.id);
    }

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Bill $billId sent to Dr. ${doc.name} for review'),
          backgroundColor: const Color(0xFF15803D),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(clinicConfigStreamProvider).value ?? const ClinicConfig();
    final allPatients = ref.watch(patientsStreamProvider).value ?? [];

    return Padding(
      padding: EdgeInsets.only(
        top: 24,
        left: 24,
        right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Create New Bill',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: RxTokens.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Itemize clinic fees & consultation charges',
                    style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textMuted),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: RxTokens.textMuted),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: RxTokens.borderLight),
          const SizedBox(height: 16),

          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Patient selection
                  Text(
                    'Patient *',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textLabel),
                  ),
                  const SizedBox(height: 6),
                  if (_selectedPatient == null) ...[
                    RxInputContainer(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                      child: DropdownButtonFormField<PatientRx>(
                        isExpanded: true,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: RxTokens.textMuted),
                        decoration: const InputDecoration(
                          hintText: 'Select registered patient...',
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                        ),
                        items: allPatients.map((p) {
                          return DropdownMenuItem(
                            value: p,
                            child: Text('${p.name} (${RxFormatters.formatPhone(p.phone)})'),
                          );
                        }).toList(),
                        onChanged: (p) {
                          setState(() {
                            _selectedPatient = p;
                            if (_items.isEmpty) {
                              _addItem(BillCategory.consultation, 'Consultation Fee', config.fees.consultationOrthopaedics);
                              if (p != null && !p.registrationFeeBilled) {
                                _addItem(BillCategory.registration, 'First Visit Registration', config.fees.registration);
                              }
                            }
                          });
                        },
                      ),
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: RxTokens.lightBlueBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: RxTokens.primaryBlue,
                            child: Text(
                              _selectedPatient!.name.isNotEmpty ? _selectedPatient!.name[0] : 'P',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _selectedPatient!.name,
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                    color: RxTokens.textDark,
                                  ),
                                ),
                                Text(
                                  RxFormatters.formatPhone(_selectedPatient!.phone),
                                  style: GoogleFonts.inter(fontSize: 12.5, color: RxTokens.textMuted),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _selectedPatient = null),
                            child: Text(
                              'Change',
                              style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: RxTokens.primaryBlue),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Doctor selection
                  Text(
                    'Consulting Doctor *',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textLabel),
                  ),
                  const SizedBox(height: 6),
                  RxInputContainer(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedDoctorId,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: RxTokens.textMuted),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                      items: config.doctors.map((d) {
                        return DropdownMenuItem(value: d.id, child: Text(d.name));
                      }).toList(),
                      onChanged: (v) => setState(() => _selectedDoctorId = v),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Quick Add Category Pills
                  Text(
                    'Quick Add Items:',
                    style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: RxTokens.textLabel),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (_selectedPatient != null && !_selectedPatient!.registrationFeeBilled && !_items.any((i) => i.category == BillCategory.registration))
                        _buildQuickAddChip(
                          'Registration (₹${config.fees.registration.toInt()})',
                          () => _addItem(BillCategory.registration, 'First Visit Registration', config.fees.registration),
                        ),
                      _buildQuickAddChip(
                        'Consultation (₹${config.fees.consultationOrthopaedics.toInt()})',
                        () => _addItem(BillCategory.consultation, 'Consultation Fee', config.fees.consultationOrthopaedics),
                      ),
                      _buildQuickAddChip(
                        'Procedure (₹${config.fees.procedure.toInt()})',
                        () => _addItem(BillCategory.procedure, 'Dressing / Minor Procedure', config.fees.procedure),
                      ),
                      _buildQuickAddChip(
                        'X-Ray (₹${config.fees.xray.toInt()})',
                        () => _addItem(BillCategory.xray, 'X-Ray Standing View', config.fees.xray),
                      ),
                      _buildQuickAddChip(
                        'Medicine Fee',
                        () => _addItem(BillCategory.medicine, 'Prescription Medicines', 350.0),
                      ),
                      _buildQuickAddChip(
                        'Custom Item',
                        () => _addItem(BillCategory.others, 'Additional Service', 100.0),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Line Items List
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Line Items (${_items.length})',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: RxTokens.textDark,
                        ),
                      ),
                      if (_items.isNotEmpty)
                        Text(
                          'Total: ${RxFormatters.formatCurrency(_totalAmount)}',
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w700,
                            color: RxTokens.primaryBlue,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  if (_items.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                      decoration: BoxDecoration(
                        color: RxTokens.inputFill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.playlist_add_rounded, size: 36, color: RxTokens.textHint),
                          const SizedBox(height: 8),
                          Text(
                            'No items added yet',
                            style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: RxTokens.textDark),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap the quick add category chips above to populate items.',
                            style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textMuted),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    ...List.generate(_items.length, (idx) {
                      final item = _items[idx];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: RxTokens.inputFill,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextFormField(
                                initialValue: item.name,
                                style: GoogleFonts.inter(fontSize: 13.5, color: RxTokens.textDark),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                ),
                                onChanged: (val) {
                                  _items[idx] = item.copyWith(name: val);
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                initialValue: item.amount.toStringAsFixed(0),
                                keyboardType: TextInputType.number,
                                style: GoogleFonts.inter(fontSize: 13.5, fontWeight: FontWeight.w600, color: RxTokens.textDark),
                                decoration: const InputDecoration(
                                  prefixText: '₹ ',
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                ),
                                onChanged: (val) {
                                  final amt = double.tryParse(val) ?? 0;
                                  setState(() {
                                    _items[idx] = item.copyWith(amount: amt);
                                  });
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 18),
                              onPressed: () {
                                setState(() => _items.removeAt(idx));
                              },
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: RxTokens.borderLight),
          const SizedBox(height: 14),

          // Footer
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total Bill Amount', style: GoogleFonts.inter(fontSize: 12, color: RxTokens.textMuted)),
                  Text(
                    RxFormatters.formatCurrency(_totalAmount),
                    style: GoogleFonts.firaCode(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: RxTokens.primaryBlue,
                    ),
                  ),
                ],
              ),
              RxPrimaryButton(
                label: 'Send to Doctor for Review',
                icon: Icons.send_rounded,
                onPressed: _selectedPatient != null && _items.isNotEmpty && _totalAmount > 0
                    ? _saveBill
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAddChip(String label, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: RxTokens.inputFill,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.add_rounded, size: 16, color: RxTokens.primaryBlue),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: RxTokens.textLabel,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
