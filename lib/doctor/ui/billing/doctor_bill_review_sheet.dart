import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../receptionist/data/models/bill_rx.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../providers/doctor_session_provider.dart';
import '../../services/doctor_billing_service.dart';

class DoctorBillReviewSheet extends ConsumerStatefulWidget {
  final BillRx bill;

  const DoctorBillReviewSheet({
    super.key,
    required this.bill,
  });

  static Future<void> show(BuildContext context, BillRx bill) async {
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
        builder: (_) => DoctorBillReviewSheet(bill: bill),
      );
    } else {
      await showDialog(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760),
            child: DoctorBillReviewSheet(bill: bill),
          ),
        ),
      );
    }
  }

  @override
  ConsumerState<DoctorBillReviewSheet> createState() => _DoctorBillReviewSheetState();
}

class _DoctorBillReviewSheetState extends ConsumerState<DoctorBillReviewSheet> {
  final List<_ReviewItemDraft> _items = [];
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    for (final it in widget.bill.items) {
      _items.add(_ReviewItemDraft(
        id: it.id,
        category: it.category,
        nameCtrl: TextEditingController(text: it.name),
        amountCtrl: TextEditingController(text: it.amount.toStringAsFixed(0)),
      ));
    }
    if (_items.isEmpty) {
      _items.add(_ReviewItemDraft(
        id: 'ITEM_${DateTime.now().microsecondsSinceEpoch}',
        category: BillCategory.consultation,
        nameCtrl: TextEditingController(text: 'Consultation Fee'),
        amountCtrl: TextEditingController(text: '600'),
      ));
    }
  }

  @override
  void dispose() {
    for (final it in _items) {
      it.dispose();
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
      _items.add(_ReviewItemDraft(
        id: 'ITEM_${DateTime.now().microsecondsSinceEpoch}',
        category: BillCategory.procedure,
        nameCtrl: TextEditingController(),
        amountCtrl: TextEditingController(),
      ));
    });
  }

  void _removeItem(int index) {
    if (_items.length <= 1) return;
    setState(() {
      final it = _items.removeAt(index);
      it.dispose();
    });
  }

  Future<void> _handleApprove() async {
    for (final it in _items) {
      if (it.nameCtrl.text.trim().isEmpty || (double.tryParse(it.amountCtrl.text.trim()) ?? 0) <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please verify item names and amounts')),
        );
        return;
      }
    }

    setState(() => _isProcessing = true);
    final doctor = ref.read(doctorSessionProvider);

    final editedItems = _items.map((it) {
      return BillLineItem(
        id: it.id,
        category: it.category,
        name: it.nameCtrl.text.trim(),
        amount: double.tryParse(it.amountCtrl.text.trim()) ?? 0.0,
      );
    }).toList();

    try {
      await ref.read(doctorBillingServiceProvider).approveBill(
            bill: widget.bill,
            doctorName: doctor.name,
            editedItems: editedItems,
          );

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Bill #${widget.bill.id} approved and saved to patient record!'),
            backgroundColor: const Color(0xFF15803D),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to approve bill: $e')),
        );
      }
    }
  }

  Future<void> _handleReject() async {
    final reasonCtrl = TextEditingController();
    final shouldReject = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Reject Bill',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter the reason for rejection to send to receptionist:',
              style: GoogleFonts.inter(fontSize: 13, color: RxTokens.textMuted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'e.g. Wrong patient or incorrect item charges',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reject Bill', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (shouldReject != true) return;
    final reason = reasonCtrl.text.trim().isEmpty ? 'Rejected by doctor' : reasonCtrl.text.trim();

    setState(() => _isProcessing = true);
    final doctor = ref.read(doctorSessionProvider);

    try {
      await ref.read(doctorBillingServiceProvider).rejectBill(
            bill: widget.bill,
            doctorName: doctor.name,
            reason: reason,
          );

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Bill #${widget.bill.id} rejected.'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to reject bill: $e')),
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
          'Review Bill #${widget.bill.id}',
          style: GoogleFonts.inter(
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isPhone ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Bill & Patient metadata card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        widget.bill.patientName,
                        style: GoogleFonts.inter(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: RxTokens.textDark,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'AWAITING REVIEW',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFFB45309),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.bill.patientPhone} · Date: ${widget.bill.date}',
                    style: GoogleFonts.inter(fontSize: 12.5, color: RxTokens.textMuted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Created by: Receptionist · Review required before patient bill is finalized',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: RxTokens.primaryBlue,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Items Review / Edit section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Bill Items (Editable by Doctor)',
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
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
                        Expanded(
                          flex: 4,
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
                                child: Text(cat.name[0].toUpperCase() + cat.name.substring(1)),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => draft.category = val);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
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
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: draft.nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Description',
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 16),

            // Computed Total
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
                    'Reviewed Total',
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
            const SizedBox(height: 24),

            // Approval & Rejection Action Row
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: Text(
                      'Reject',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                    ),
                    onPressed: _isProcessing ? null : _handleReject,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                    label: Text(
                      _isProcessing ? 'Approving...' : 'Approve & Save',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                    ),
                    onPressed: _isProcessing ? null : _handleApprove,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _ReviewItemDraft {
  final String id;
  BillCategory category;
  final TextEditingController nameCtrl;
  final TextEditingController amountCtrl;

  _ReviewItemDraft({
    required this.id,
    required this.category,
    required this.nameCtrl,
    required this.amountCtrl,
  });

  void dispose() {
    nameCtrl.dispose();
    amountCtrl.dispose();
  }
}
