import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/utils/bill_category_detector.dart';
import '../../../core/utils/bill_line_item_deduplicator.dart';
import '../../../shared/widgets/center_loading_overlay.dart';
import '../../../receptionist/data/models/bill_rx.dart';
import '../../../receptionist/ui/breakpoints.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../providers/doctor_session_provider.dart';
import '../../services/doctor_billing_service.dart';
import 'minimal_bill_item_row.dart';

/// Allows doctors to edit line items on any existing bill (Ways 1, 2 & 3).
class DoctorBillEditorSheet extends ConsumerStatefulWidget {
  final BillRx bill;

  const DoctorBillEditorSheet({
    super.key,
    required this.bill,
  });

  static Future<void> show(BuildContext context, BillRx bill) async {
    final isPhone = RxBreakpoints.isPhone(context);
    if (isPhone) {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        enableDrag: false,
        useSafeArea: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.92,
          child: DoctorBillEditorSheet(bill: bill),
        ),
      );
    } else {
      await showDialog(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760),
            child: DoctorBillEditorSheet(bill: bill),
          ),
        ),
      );
    }
  }

  @override
  ConsumerState<DoctorBillEditorSheet> createState() =>
      _DoctorBillEditorSheetState();
}

class _DoctorBillEditorSheetState extends ConsumerState<DoctorBillEditorSheet> {
  final List<_EditItemDraft> _items = [];
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    for (final it in widget.bill.items) {
      _items.add(_EditItemDraft(
        id: it.id,
        category: it.category,
        nameCtrl: TextEditingController(text: it.name),
        amountCtrl: TextEditingController(text: it.amount.toStringAsFixed(0)),
      ));
    }
    if (_items.isEmpty) {
      _items.add(_EditItemDraft(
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
      sum += double.tryParse(it.amountCtrl.text.trim()) ?? 0.0;
    }
    return sum;
  }

  void _addItem() {
    setState(() {
      _items.add(_EditItemDraft(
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
      final item = _items.removeAt(index);
      item.dispose();
    });
  }

  Future<void> _handleSave() async {
    final doctor = ref.read(doctorSessionProvider);
    if (!DoctorBillingService.isBillOwnedByDoctor(widget.bill, doctor)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Only ${widget.bill.doctorName} can edit this bill.'),
        ),
      );
      return;
    }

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

    final duplicate = BillLineItemDeduplicator.findFirstDuplicate(
      _items.map((it) => it.nameCtrl.text),
    );
    if (duplicate != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Duplicate item "$duplicate" is not allowed. Please remove or rename it.',
          ),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    final updatedItems = _items.map((it) {
      final itemName = it.nameCtrl.text.trim();
      return BillLineItem(
        id: it.id,
        category: BillCategoryDetector.detect(itemName),
        name: itemName,
        amount: double.tryParse(it.amountCtrl.text.trim()) ?? 0.0,
      );
    }).toList();

    try {
      await CenterLoadingOverlay.run(
        context,
        () async {
          final service = ref.read(doctorBillingServiceProvider);
          if (widget.bill.isPaid) {
            // Revert to pending before editing items so payment status stays consistent.
            await service.togglePaymentStatus(widget.bill);
          }
          await service.updateBillItems(widget.bill.id, updatedItems);
        },
        message: 'Updating bill...',
      );

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Bill ${widget.bill.id} updated successfully!'),
            backgroundColor: const Color(0xFF15803D),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update bill: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
          'Edit Bill ${widget.bill.id}',
          style: GoogleFonts.inter(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: RxTokens.textDark,
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0xFFE2E8F0)),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.person_outline_rounded,
                        color: RxTokens.primaryBlue,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.bill.patientName,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: RxTokens.textDark,
                              ),
                            ),
                            Text(
                              '${widget.bill.patientPhone} · ${widget.bill.date}',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: RxTokens.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.bill.isPaid) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: Color(0xFFB45309),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Saving edits will revert this bill to Pending so you can confirm the updated payment.',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Bill Items',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: RxTokens.textDark,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _addItem,
                      icon: const Icon(Icons.add_circle_outline, size: 18),
                      label: const Text('Add Item'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                QuickBillPresetChips(
                  onPresetTap: (name, amount) {
                    setState(() {
                      _items.add(
                        _EditItemDraft(
                          id: 'ITEM_${DateTime.now().microsecondsSinceEpoch}',
                          category: BillCategoryDetector.detect(name),
                          nameCtrl: TextEditingController(text: name),
                          amountCtrl: TextEditingController(text: amount),
                        ),
                      );
                    });
                  },
                ),
                const SizedBox(height: 10),
                ...List.generate(_items.length, (idx) {
                  final item = _items[idx];
                  return MinimalBillItemRow(
                    nameCtrl: item.nameCtrl,
                    amountCtrl: item.amountCtrl,
                    canDelete: _items.length > 1,
                    onDelete: () => _removeItem(idx),
                    onChanged: () => setState(() {}),
                  );
                }),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Updated Total',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: RxTokens.textMuted,
                      ),
                    ),
                    Text(
                      RxFormatters.formatCurrency(_totalAmount),
                      style: GoogleFonts.firaCode(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: RxTokens.primaryBlue,
                      ),
                    ),
                  ],
                ),
                RxPrimaryButton(
                  label: _isSaving ? 'Saving...' : 'Save Changes',
                  icon: Icons.check_rounded,
                  onPressed: _isSaving ? null : _handleSave,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EditItemDraft {
  final String id;
  BillCategory category;
  final TextEditingController nameCtrl;
  final TextEditingController amountCtrl;

  _EditItemDraft({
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
