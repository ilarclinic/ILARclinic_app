import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../receptionist/data/models/bill_rx.dart';
import '../../../receptionist/data/models/patient_rx.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../providers/doctor_session_provider.dart';
import '../../providers/patient_bills_provider.dart';
import '../../services/doctor_billing_service.dart';

class DoctorBillCreatorSheet extends ConsumerStatefulWidget {
  final PatientRx patient;

  const DoctorBillCreatorSheet({
    super.key,
    required this.patient,
  });

  static Future<void> show(BuildContext context, PatientRx patient) async {
    final isPhone = RxBreakpoints.isPhone(context);
    if (isPhone) {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => DoctorBillCreatorSheet(patient: patient),
      );
    } else {
      await showDialog(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760),
            child: DoctorBillCreatorSheet(patient: patient),
          ),
        ),
      );
    }
  }

  @override
  ConsumerState<DoctorBillCreatorSheet> createState() => _DoctorBillCreatorSheetState();
}

class _DoctorBillCreatorSheetState extends ConsumerState<DoctorBillCreatorSheet> {
  final List<_BillItemDraft> _items = [];
  PaymentStatus _status = PaymentStatus.pending;
  PaymentMethod _method = PaymentMethod.cash;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _items.add(_BillItemDraft(
      category: BillCategory.consultation,
      nameCtrl: TextEditingController(text: 'Consultation Fee'),
      amountCtrl: TextEditingController(text: '600'),
    ));
  }

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  double get _totalAmount {
    double sum = 0;
    for (final it in _items) {
      final amt = double.tryParse(it.amountCtrl.text.trim()) ?? 0.0;
      sum += amt;
    }
    return sum;
  }

  void _addItem() {
    setState(() {
      _items.add(_BillItemDraft(
        category: BillCategory.procedure,
        nameCtrl: TextEditingController(),
        amountCtrl: TextEditingController(),
      ));
    });
  }

  void _removeItem(int index) {
    if (_items.length <= 1) return;
    setState(() {
      final item = _items.removeAt(index);
      item.dispose();
    });
  }

  Future<void> _handleSave() async {
    if (_items.isEmpty) return;
    for (final it in _items) {
      if (it.nameCtrl.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a name for all line items')),
        );
        return;
      }
      final amt = double.tryParse(it.amountCtrl.text.trim());
      if (amt == null || amt <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter a valid amount for all items')),
        );
        return;
      }
    }

    setState(() => _isSaving = true);
    final doctor = ref.read(doctorSessionProvider);

    final lineItems = _items.map((it) {
      return BillLineItem(
        id: 'ITEM_${DateTime.now().microsecondsSinceEpoch}',
        category: it.category,
        name: it.nameCtrl.text.trim(),
        amount: double.tryParse(it.amountCtrl.text.trim()) ?? 0.0,
      );
    }).toList();

    try {
      await ref.read(doctorBillingServiceProvider).createManualDoctorBill(
            patientId: widget.patient.id,
            patientName: widget.patient.name,
            patientPhone: widget.patient.phone,
            doctorName: doctor.name,
            doctorSpecialty: doctor.specialty,
            items: lineItems,
            paymentStatus: _status,
            paymentMethod: _status == PaymentStatus.paid ? _method : null,
          );

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Bill created successfully for ${widget.patient.name}!'),
            backgroundColor: const Color(0xFF15803D),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create bill: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = RxBreakpoints.isPhone(context);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: RxTokens.textDark),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Create Bill',
          style: GoogleFonts.inter(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: RxPrimaryButton(
              label: _isSaving ? 'Saving...' : 'Save Bill',
              icon: Icons.check_circle_outline_rounded,
              height: 38,
              onPressed: _isSaving ? null : _handleSave,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isPhone ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Patient Header Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: RxTokens.softBluePill,
                    child: Text(
                      widget.patient.name.isNotEmpty
                          ? widget.patient.name[0].toUpperCase()
                          : 'P',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.bold,
                        color: RxTokens.primaryBlue,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.patient.name,
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: RxTokens.textDark,
                          ),
                        ),
                        Text(
                          '${widget.patient.phone} · Patient ID: ${widget.patient.id}',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: RxTokens.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── Section 1: Existing Rx Consultation Bill Reference ───────
            () {
              final patientBills =
                  ref.watch(patientBillsProvider(widget.patient.id));
              final rxBills = patientBills
                  .where((b) =>
                      b.billSource == 'rx_generated' || b.prescriptionId != null)
                  .toList();
              if (rxBills.isEmpty) return const SizedBox.shrink();

              final latestRxBill = rxBills.first;

              return Container(
                margin: const EdgeInsets.only(bottom: 20),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.receipt_long_rounded,
                                size: 16, color: Color(0xFF16A34A)),
                            const SizedBox(width: 6),
                            Text(
                              'Rx Consultation Bill (${latestRxBill.id})',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF15803D),
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: latestRxBill.isPaid
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            latestRxBill.isPaid ? 'PAID' : 'PENDING',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: latestRxBill.isPaid
                                  ? const Color(0xFF166534)
                                  : const Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...latestRxBill.items.map(
                      (item) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '• ${item.name}',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: const Color(0xFF334155),
                              ),
                            ),
                            Text(
                              RxFormatters.formatCurrency(item.amount),
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 14, color: Color(0xFFDCFCE7)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Prescription Total',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF15803D),
                          ),
                        ),
                        Text(
                          RxFormatters.formatCurrency(latestRxBill.totalAmount),
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF15803D),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () {
                          setState(() {
                            for (final rxItem in latestRxBill.items) {
                              _items.add(_BillItemDraft(
                                category: rxItem.category,
                                nameCtrl: TextEditingController(text: rxItem.name),
                                amountCtrl: TextEditingController(
                                  text: rxItem.amount % 1 == 0
                                      ? rxItem.amount.toInt().toString()
                                      : rxItem.amount.toString(),
                                ),
                              ));
                            }
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Imported items from Rx Consultation Bill'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 14, color: Color(0xFF16A34A)),
                        label: Text(
                          'Import Items into Bill',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF16A34A),
                          ),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          backgroundColor: const Color(0xFFDCFCE7),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }(),

            // Line items header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Bill Items',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: RxTokens.textDark,
                  ),
                ),
                TextButton.icon(
                  onPressed: _addItem,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Item'),
                ),
              ],
            ),
            const SizedBox(height: 8),

            ...List.generate(_items.length, (idx) {
              final draft = _items[idx];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        // Category Dropdown
                        Expanded(
                          flex: isPhone ? 5 : 4,
                          child: DropdownButtonFormField<BillCategory>(
                            initialValue: draft.category,
                            decoration: InputDecoration(
                              labelText: 'Category',
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            items: BillCategory.values.map((cat) {
                              return DropdownMenuItem(
                                value: cat,
                                child: Text(
                                  cat.name[0].toUpperCase() + cat.name.substring(1),
                                  style: GoogleFonts.inter(fontSize: 13),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => draft.category = val);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Amount input
                        Expanded(
                          flex: 3,
                          child: TextFormField(
                            controller: draft.amountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              labelText: 'Amount (₹)',
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        if (_items.length > 1) ...[
                          const SizedBox(width: 4),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                            onPressed: () => _removeItem(idx),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Item Name
                    TextFormField(
                      controller: draft.nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Description / Item Name',
                        hintText: 'e.g. Consultation, Blood Test, Dressing...',
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 16),

            // Total Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total Amount',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: RxTokens.primaryBlue,
                    ),
                  ),
                  Text(
                    RxFormatters.formatCurrency(_totalAmount),
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: RxTokens.primaryBlue,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Payment Status selection
            Text(
              'Payment Status',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: RxTokens.textDark,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _status = PaymentStatus.pending),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _status == PaymentStatus.pending ? const Color(0xFFFEF3C7) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _status == PaymentStatus.pending ? const Color(0xFFFDE68A) : const Color(0xFFE2E8F0),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Pending',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          color: _status == PaymentStatus.pending ? const Color(0xFFB45309) : RxTokens.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _status = PaymentStatus.paid),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: _status == PaymentStatus.paid ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _status == PaymentStatus.paid ? const Color(0xFFBBF7D0) : const Color(0xFFE2E8F0),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Paid',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          color: _status == PaymentStatus.paid ? const Color(0xFF15803D) : RxTokens.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_status == PaymentStatus.paid) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<PaymentMethod>(
                initialValue: _method,
                decoration: InputDecoration(
                  labelText: 'Payment Method',
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
                items: PaymentMethod.values.map((m) {
                  return DropdownMenuItem(
                    value: m,
                    child: Text(m.name.toUpperCase()),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _method = val);
                },
              ),
            ],
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _BillItemDraft {
  BillCategory category;
  final TextEditingController nameCtrl;
  final TextEditingController amountCtrl;

  _BillItemDraft({
    required this.category,
    required this.nameCtrl,
    required this.amountCtrl,
  });

  void dispose() {
    nameCtrl.dispose();
    amountCtrl.dispose();
  }
}
