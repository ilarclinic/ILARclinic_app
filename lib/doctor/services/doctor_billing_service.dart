import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/services/brevo_email_service.dart';
import '../../core/services/clinic_notification_service.dart';
import '../../core/services/firestore_collections.dart';
import '../data/models/doctor_profile_rx.dart';
import '../../receptionist/data/models/bill_rx.dart';
import '../../receptionist/data/repositories/bills_repository.dart';
import '../../receptionist/providers/billing_service.dart';
import '../../receptionist/providers/receptionist_providers.dart';

class DoctorBillingService {
  final BillsRepository _billsRepo;
  final BillingService _billingService;

  DoctorBillingService(this._billsRepo, this._billingService);

  /// Returns true when [bill] belongs to [doctor].
  static bool isBillOwnedByDoctor(BillRx bill, DoctorProfileRx doctor) {
    final billDoc = bill.doctorName.toLowerCase().trim();
    final activeDoc = doctor.name.toLowerCase().trim();
    if (billDoc.isEmpty || activeDoc.isEmpty) return false;
    if (billDoc == activeDoc ||
        billDoc.contains(activeDoc) ||
        activeDoc.contains(billDoc)) {
      return true;
    }
    if (doctor.id.toLowerCase().contains('ramprasath') &&
        billDoc.contains('ramprasath')) {
      return true;
    }
    if (doctor.id.toLowerCase().contains('anuradha') &&
        billDoc.contains('anuradha')) {
      return true;
    }
    return false;
  }

  /// Creates a manual doctor bill (Flow 2)
  Future<BillRx> createManualDoctorBill({
    required String patientId,
    required String patientName,
    required String patientPhone,
    required String doctorName,
    required String doctorSpecialty,
    required List<BillLineItem> items,
    PaymentStatus paymentStatus = PaymentStatus.pending,
    PaymentMethod? paymentMethod,
  }) async {
    final now = DateTime.now();
    final dateYMD = DateFormat('yyyy-MM-dd').format(now);
    final billId = await _billingService.generateNextBillId(dateYMD);

    double total = 0;
    for (final it in items) {
      total += it.amount;
    }

    final bill = BillRx(
      id: billId,
      patientId: patientId,
      patientName: patientName,
      patientPhone: patientPhone,
      doctorName: doctorName,
      doctorSpecialty: doctorSpecialty,
      date: dateYMD,
      items: items,
      totalAmount: double.parse(total.toStringAsFixed(2)),
      paymentStatus: paymentStatus,
      paymentMethod: paymentMethod,
      paidAt: paymentStatus == PaymentStatus.paid ? now : null,
      isSeenByReceptionist: false,
      createdAt: now,
      createdByRole: 'doctor',
      billSource: 'doctor_manual',
      reviewStatus: 'none',
      storedInPatient: true,
    );

    await _billsRepo.createBill(bill);

    // Notify receptionist via central service
    try {
      await ClinicNotificationService.onBillCreatedByDoctor(
        billId: bill.id,
        patientId: patientId,
        patientName: patientName,
        doctorName: doctorName,
        totalAmount: bill.totalAmount,
      );
    } catch (e) {
      debugPrint('Failed to send receptionist notification: $e');
    }

    try {
      await BrevoEmailService.sendBillingAlert(
        bill: bill,
        eventTitle: 'Bill Created ($doctorName)',
      );
    } catch (e) {
      debugPrint('Failed to send bill created email: $e');
    }

    return bill;
  }

  /// Doctor reviews and approves a receptionist bill (Flow 3)
  Future<void> approveBill({
    required BillRx bill,
    required String doctorName,
    List<BillLineItem>? editedItems,
  }) async {
    if (editedItems != null && editedItems.isNotEmpty) {
      await _billsRepo.updateItems(bill.id, editedItems);
    }

    await _billsRepo.updateReviewStatus(
      bill.id,
      reviewStatus: 'approved',
      storedInPatient: true,
    );

    // Notify Receptionist via central service
    try {
      await ClinicNotificationService.onBillApproved(
        billId: bill.id,
        patientId: bill.patientId,
        patientName: bill.patientName,
        doctorName: doctorName,
      );
    } catch (e) {
      debugPrint('Failed to notify bill approval: $e');
    }

    try {
      await BrevoEmailService.sendBillingAlert(
        bill: bill,
        eventTitle: 'Bill Approved by $doctorName',
      );
    } catch (e) {
      debugPrint('Failed to send bill approval email: $e');
    }
  }

  /// Doctor rejects a receptionist bill (Flow 3)
  Future<void> rejectBill({
    required BillRx bill,
    required String doctorName,
    required String reason,
  }) async {
    await _billsRepo.updateReviewStatus(
      bill.id,
      reviewStatus: 'rejected',
      rejectionReason: reason,
      storedInPatient: false,
    );

    // Notify Receptionist via central service
    try {
      await ClinicNotificationService.onBillRejected(
        billId: bill.id,
        patientId: bill.patientId,
        patientName: bill.patientName,
        doctorName: doctorName,
        reason: reason,
      );
    } catch (e) {
      debugPrint('Failed to notify bill rejection: $e');
    }

    try {
      await BrevoEmailService.sendBillingAlert(
        bill: bill,
        eventTitle: 'Bill Rejected by $doctorName',
        extraNote: reason,
      );
    } catch (e) {
      debugPrint('Failed to send bill rejection email: $e');
    }
  }

  /// Receptionist sends bill to doctors for review (Flow 3 creation)
  Future<void> sendBillForDoctorReview({
    required BillRx bill,
  }) async {
    try {
      await ClinicNotificationService.onBillReviewRequest(
        billId: bill.id,
        patientId: bill.patientId,
        patientName: bill.patientName,
        totalAmount: bill.totalAmount,
      );
    } catch (e) {
      debugPrint('Failed to send doctor review notification: $e');
    }

    try {
      await BrevoEmailService.sendBillingAlert(
        bill: bill,
        eventTitle: 'Bill Sent for Doctor Review',
      );
    } catch (e) {
      debugPrint('Failed to send doctor review email: $e');
    }
  }

  /// Edit line items of an existing unpaid bill (Flows 1, 2, 3)
  Future<void> updateBillItems(
    String billId,
    List<BillLineItem> items,
  ) async {
    await _billsRepo.updateItems(billId, items);
  }

  /// Sends a bill to the patient app and notifies the patient.
  Future<void> sendBillToPatient({
    required BillRx bill,
    required String doctorName,
  }) async {
    await _billsRepo.setSentToPatient(bill.id, true);
    try {
      if (bill.patientPhone.isNotEmpty) {
        await ClinicNotificationService.onBillSentToPatient(
          billId: bill.id,
          patientId: bill.patientId,
          patientPhone: bill.patientPhone,
          doctorName: doctorName,
          totalAmount: bill.totalAmount,
        );
      }
    } catch (e) {
      debugPrint('Failed to send bill notification to patient: $e');
    }
  }

  /// Retracts a bill from the patient app.
  Future<void> retractBillFromPatient(String billId) async {
    await _billsRepo.setSentToPatient(billId, false);
  }

  /// Delete bill
  Future<void> deleteBill(String billId) async {
    await _billsRepo.deleteBill(billId);
  }

  /// Toggle or update payment status and notify patient + doctors
  Future<void> togglePaymentStatus(BillRx bill, [PaymentMethod method = PaymentMethod.cash]) async {
    if (bill.isPaid) {
      // Revert to pending
      try {
        await FirebaseFirestore.instance
            .collection(FirestoreCollections.bills)
            .doc(bill.id)
            .update({
          'paymentStatus': PaymentStatus.pending.name,
          'paymentMethod': null,
          'paidAt': null,
        });
      } catch (e) {
        debugPrint('Error marking bill pending: $e');
      }
    } else {
      await _billsRepo.markAsPaid(bill.id, method);
      // Notify patient + doctors that bill is paid
      try {
        if (bill.patientPhone.isNotEmpty) {
          await ClinicNotificationService.onBillPaid(
            billId: bill.id,
            patientId: bill.patientId,
            patientPhone: bill.patientPhone,
            patientName: bill.patientName,
            totalAmount: bill.totalAmount,
            paymentMethod: method.name,
          );
        }
      } catch (e) {
        debugPrint('Error sending bill paid notification: $e');
      }

      try {
        await BrevoEmailService.sendBillingAlert(
          bill: bill.copyWith(
            paymentStatus: PaymentStatus.paid,
            paymentMethod: method,
          ),
          eventTitle: 'Payment Received',
        );
      } catch (e) {
        debugPrint('Error sending bill paid email: $e');
      }
    }
  }
}

final doctorBillingServiceProvider = Provider<DoctorBillingService>((ref) {
  final billsRepo = ref.watch(billsRepositoryProvider);
  final billingService = ref.watch(billingServiceProvider);
  return DoctorBillingService(billsRepo, billingService);
});
