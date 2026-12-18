import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../receptionist/data/models/bill_rx.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';

/// Prompts the doctor to choose Cash, Card, or UPI when marking a bill as paid.
class PaymentMethodPickerDialog extends StatelessWidget {
  final BillRx bill;

  const PaymentMethodPickerDialog({super.key, required this.bill});

  static Future<PaymentMethod?> show(BuildContext context, BillRx bill) {
    return showDialog<PaymentMethod>(
      context: context,
      builder: (_) => PaymentMethodPickerDialog(bill: bill),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        'Select Payment Method',
        style: GoogleFonts.inter(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: RxTokens.textDark,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Mark ${bill.id} (${RxFormatters.formatCurrency(bill.totalAmount)}) as Paid via:',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: RxTokens.textMuted,
            ),
          ),
          const SizedBox(height: 16),
          _MethodOptionTile(
            icon: Icons.payments_outlined,
            label: 'Cash',
            subtitle: 'Collected in cash at clinic',
            accentColor: const Color(0xFF15803D),
            onTap: () => Navigator.of(context).pop(PaymentMethod.cash),
          ),
          const SizedBox(height: 10),
          _MethodOptionTile(
            icon: Icons.qr_code_2_rounded,
            label: 'UPI',
            subtitle: 'GPay / PhonePe / Paytm / QR',
            accentColor: const Color(0xFF034DA2),
            onTap: () => Navigator.of(context).pop(PaymentMethod.upi),
          ),
          const SizedBox(height: 10),
          _MethodOptionTile(
            icon: Icons.credit_card_rounded,
            label: 'Card',
            subtitle: 'Debit or credit card POS',
            accentColor: const Color(0xFF7C3AED),
            onTap: () => Navigator.of(context).pop(PaymentMethod.card),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancel',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w600,
              color: RxTokens.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}

class _MethodOptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color accentColor;
  final VoidCallback onTap;

  const _MethodOptionTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          color: const Color(0xFFF8FAFC),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: accentColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: RxTokens.textDark,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: RxTokens.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: RxTokens.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
