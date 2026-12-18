import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../receptionist/ui/shared/rx_ui.dart';

/// Compact single-row bill line-item editor without manual category dropdowns.
/// Category is auto-detected from [nameCtrl.text] on save.
class MinimalBillItemRow extends StatelessWidget {
  final TextEditingController nameCtrl;
  final TextEditingController amountCtrl;
  final bool canDelete;
  final VoidCallback? onDelete;
  final VoidCallback onChanged;

  const MinimalBillItemRow({
    super.key,
    required this.nameCtrl,
    required this.amountCtrl,
    required this.canDelete,
    this.onDelete,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextFormField(
              controller: nameCtrl,
              onChanged: (_) => onChanged(),
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: RxTokens.textDark,
              ),
              decoration: InputDecoration(
                hintText: 'Service / Item (e.g. Consultation, X-Ray)',
                hintStyle: GoogleFonts.inter(
                  fontSize: 13,
                  color: RxTokens.textMuted,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          Container(
            width: 1,
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            color: const Color(0xFFE2E8F0),
          ),
          SizedBox(
            width: 88,
            child: TextFormField(
              controller: amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.right,
              onChanged: (_) => onChanged(),
              style: GoogleFonts.firaCode(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: RxTokens.textDark,
              ),
              decoration: InputDecoration(
                prefixText: '₹',
                prefixStyle: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: RxTokens.textMuted,
                ),
                hintText: '0',
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          if (canDelete) ...[
            const SizedBox(width: 4),
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: const Icon(
                Icons.close_rounded,
                size: 18,
                color: Colors.redAccent,
              ),
              tooltip: 'Remove item',
              onPressed: onDelete,
            ),
          ],
        ],
      ),
    );
  }
}

/// Optional 1-tap preset chips for common clinic services.
class QuickBillPresetChips extends StatefulWidget {
  final void Function(String name, String amount) onPresetTap;

  const QuickBillPresetChips({super.key, required this.onPresetTap});

  static const _presets = [
    ('Consultation', '600'),
    ('Follow-up', '400'),
    ('Dressing', '300'),
    ('X-Ray', '800'),
    ('Injection', '200'),
  ];

  @override
  State<QuickBillPresetChips> createState() => _QuickBillPresetChipsState();
}

class _QuickBillPresetChipsState extends State<QuickBillPresetChips> {
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerSignal: (event) {
        if (event is PointerScrollEvent && _scrollCtrl.hasClients) {
          final delta = event.scrollDelta.dx != 0
              ? event.scrollDelta.dx
              : event.scrollDelta.dy;
          final target = (_scrollCtrl.offset + delta).clamp(
            0.0,
            _scrollCtrl.position.maxScrollExtent,
          );
          _scrollCtrl.jumpTo(target);
        }
      },
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: const {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.trackpad,
            PointerDeviceKind.stylus,
          },
        ),
        child: Scrollbar(
          controller: _scrollCtrl,
          thickness: 3,
          radius: const Radius.circular(4),
          child: SingleChildScrollView(
            controller: _scrollCtrl,
            scrollDirection: Axis.horizontal,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: QuickBillPresetChips._presets.map((preset) {
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    backgroundColor: const Color(0xFFEFF6FF),
                    side: const BorderSide(color: Color(0xFFBFDBFE)),
                    avatar: const Icon(
                      Icons.add_rounded,
                      size: 15,
                      color: RxTokens.primaryBlue,
                    ),
                    label: Text(
                      '${preset.$1} ₹${preset.$2}',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: RxTokens.primaryBlue,
                      ),
                    ),
                    onPressed: () => widget.onPresetTap(preset.$1, preset.$2),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}
