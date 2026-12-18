import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../shared/widgets/center_loading_overlay.dart';
import '../../../core/services/bill_pdf_service.dart';
import '../../../receptionist/data/models/bill_rx.dart';
import '../../../receptionist/providers/receptionist_providers.dart';
import '../../../receptionist/ui/shared/rx_formatters.dart';
import '../../../receptionist/ui/shared/rx_ui.dart';
import '../../providers/doctor_session_provider.dart';
import '../../services/doctor_billing_service.dart';
import 'doctor_bill_editor_sheet.dart';
import 'doctor_bill_review_sheet.dart';
import 'payment_method_picker_sheet.dart';

/// Shared bill management card for Doctor Patient Details and Doctor Billing tab.
/// Supports Review (Approve/Reject), Edit, Mark Paid (Cash/Card/UPI), Undo Paid, and Delete.
class DoctorBillCard extends ConsumerWidget {
  final BillRx bill;
  final bool showPatientInfo;

  const DoctorBillCard({
    super.key,
    required this.bill,
    this.showPatientInfo = false,
  });

  String get _sourceLabel {
    if (bill.billSource == 'doctor_manual') return 'Doctor Manual';
    if (bill.billSource == 'receptionist_created') return 'Receptionist';
    return 'Rx Consultation';
  }

  String _paidBadgeLabel() {
    if (!bill.isPaid) return 'PENDING';
    final method = bill.paymentMethod?.name.toUpperCase();
    return method != null ? 'PAID · $method' : 'PAID';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doctor = ref.watch(doctorSessionProvider);
    final isOwner = DoctorBillingService.isBillOwnedByDoctor(bill, doctor);
    final isAwaitingReview = bill.isPendingReview;
    final isRejected = bill.isRejected;
    final isPaid = bill.isPaid;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: RxTokens.cardShadow,
        border: isAwaitingReview
            ? Border.all(color: const Color(0xFFFDE68A), width: 1.5)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            bill.id,
                            style: GoogleFonts.inter(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: RxTokens.textDark,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _sourceLabel,
                            style: GoogleFonts.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: RxTokens.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (showPatientInfo) ...[
                      const SizedBox(height: 4),
                      Text(
                        bill.patientPhone.isNotEmpty
                            ? '${bill.patientName} · ${bill.patientPhone}'
                            : bill.patientName,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: RxTokens.textDark,
                        ),
                      ),
                    ],
                    const SizedBox(height: 3),
                    Text(
                      '${bill.date} · Created by ${bill.createdByRole == 'receptionist' ? 'Receptionist' : bill.doctorName}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: RxTokens.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  RxStatusBadge(
                    label: _paidBadgeLabel(),
                    bgColor: isPaid
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFFEF3C7),
                    textColor: isPaid
                        ? const Color(0xFF15803D)
                        : const Color(0xFFB45309),
                  ),
                  if (isAwaitingReview) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Text(
                        'REVIEW NEEDED',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFB45309),
                        ),
                      ),
                    ),
                  ] else if (isRejected) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'REJECTED',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFDC2626),
                        ),
                      ),
                    ),
                  ],
                  if (!isOwner) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Text(
                        'VIEW ONLY',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),

          if (bill.rejectionReason != null &&
              bill.rejectionReason!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Reason: ${bill.rejectionReason}',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: const Color(0xFFDC2626),
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 10),

          ...bill.items.map((item) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2.5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: RxTokens.textDark,
                      ),
                    ),
                  ),
                  Text(
                    RxFormatters.formatCurrency(item.amount),
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: RxTokens.textDark,
                    ),
                  ),
                ],
              ),
            );
          }),

          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Amount',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: RxTokens.textDark,
                ),
              ),
              Text(
                RxFormatters.formatCurrency(bill.totalAmount),
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: RxTokens.primaryBlue,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          DoctorBillActionsBar(bill: bill),
        ],
      ),
    );
  }
}

/// Shared action bar for a doctor bill (Review, Mark Paid/Unpaid, Send to Patient,
/// Edit, Share PDF, Delete). Used by both [DoctorBillCard] and the detail panel
/// in [DoctorBillingScreen].
class DoctorBillActionsBar extends ConsumerWidget {
  final BillRx bill;
  final VoidCallback? onDeleted;

  const DoctorBillActionsBar({
    super.key,
    required this.bill,
    this.onDeleted,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doctor = ref.watch(doctorSessionProvider);
    final isOwner = DoctorBillingService.isBillOwnedByDoctor(bill, doctor);
    final isAwaitingReview = bill.isPendingReview;
    final isRejected = bill.isRejected;
    final isPaid = bill.isPaid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isOwner && isAwaitingReview) ...[
          SizedBox(
            height: 34,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: RxTokens.primaryBlue,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: const Icon(Icons.rate_review_outlined, size: 15),
              label: Text(
                'Review Bill',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () => DoctorBillReviewSheet.show(context, bill),
            ),
          ),
          const SizedBox(height: 8),
        ],
        SizedBox(
          width: double.infinity,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isOwner) ...[
                  SizedBox(
                    height: 32,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isPaid
                            ? const Color(0xFFB45309)
                            : const Color(0xFF15803D),
                        side: BorderSide(
                          color: isPaid
                              ? const Color(0xFFFDE68A)
                              : const Color(0xFFBBF7D0),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: Icon(
                        isPaid
                            ? Icons.undo_rounded
                            : Icons.check_circle_outline_rounded,
                        size: 14,
                      ),
                      label: Text(
                        isPaid ? 'Mark Unpaid' : 'Mark Paid',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () async {
                        if (isPaid) {
                          await CenterLoadingOverlay.run(
                            context,
                            () => ref
                                .read(doctorBillingServiceProvider)
                                .togglePaymentStatus(bill),
                            message: 'Updating bill...',
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Bill marked as Unpaid'),
                              ),
                            );
                          }
                        } else {
                          final chosen = await PaymentMethodPickerDialog.show(
                            context,
                            bill,
                          );
                          if (chosen == null || !context.mounted) return;
                          await CenterLoadingOverlay.run(
                            context,
                            () => ref
                                .read(doctorBillingServiceProvider)
                                .togglePaymentStatus(bill, chosen),
                            message: 'Marking bill as paid...',
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Bill marked as Paid (${chosen.name.toUpperCase()})!',
                                ),
                                backgroundColor: const Color(0xFF15803D),
                              ),
                            );
                          }
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                if (isOwner && !isRejected) ...[
                  SizedBox(
                    height: 32,
                    child: !bill.sentToPatient
                        ? ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: RxTokens.primaryBlue,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: const Icon(Icons.send_rounded, size: 13),
                            label: Text(
                              'Send to Patient',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: () async {
                              final doctor = ref.read(doctorSessionProvider);
                              await CenterLoadingOverlay.run(
                                context,
                                () => ref
                                    .read(doctorBillingServiceProvider)
                                    .sendBillToPatient(
                                      bill: bill,
                                      doctorName: doctor.name,
                                    ),
                                message: 'Sending bill to patient...',
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Bill ${bill.id} sent to ${bill.patientName}\'s app!',
                                    ),
                                    backgroundColor: const Color(0xFF15803D),
                                  ),
                                );
                              }
                            },
                          )
                        : OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF15803D),
                              side: const BorderSide(
                                color: Color(0xFFBBF7D0),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: const Icon(
                              Icons.check_circle_rounded,
                              size: 13,
                            ),
                            label: Text(
                              'Sent to Patient',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: () async {
                              await CenterLoadingOverlay.run(
                                context,
                                () => ref
                                    .read(doctorBillingServiceProvider)
                                    .retractBillFromPatient(bill.id),
                                message: 'Updating bill...',
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Bill ${bill.id} hidden from patient app.',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                  ),
                  const SizedBox(width: 4),
                ],
                if (isOwner)
                  IconButton(
                    tooltip: 'Edit Bill',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: RxTokens.primaryBlue,
                      size: 18,
                    ),
                    onPressed: () => DoctorBillEditorSheet.show(context, bill),
                  ),
                IconButton(
                  tooltip: 'Share PDF',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  icon: const Icon(
                    Icons.share_outlined,
                    color: RxTokens.primaryBlue,
                    size: 18,
                  ),
                  onPressed: () {
                    final config = ref.read(clinicConfigStreamProvider).value;
                    BillPdfService.shareBillPdf(bill: bill, config: config);
                  },
                ),
                if (isOwner)
                  IconButton(
                    tooltip: 'Delete Bill',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.redAccent,
                      size: 18,
                    ),
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Delete Bill'),
                          content: Text(
                            'Are you sure you want to delete bill ${bill.id}? This cannot be undone.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: const Text('Cancel'),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFDC2626),
                              ),
                              onPressed: () => Navigator.of(ctx).pop(true),
                              child: const Text(
                                'Delete',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      );

                      if (confirm == true && context.mounted) {
                        await CenterLoadingOverlay.run(
                          context,
                          () => ref
                              .read(doctorBillingServiceProvider)
                              .deleteBill(bill.id),
                          message: 'Deleting bill...',
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Bill ${bill.id} deleted')),
                          );
                          onDeleted?.call();
                        }
                      }
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
