import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../data/models/bill_rx.dart';
import '../data/models/patient_rx.dart';
import '../data/repositories/patients_repository.dart';
import 'billing_service.dart';
import 'receptionist_providers.dart';

class BillingProvider {
  final BillingService _billingService;
  final PatientsRepository _patientsRepo;

  BillingProvider(this._billingService, this._patientsRepo);

  /// A. Pre-consultation bill (automatic when new walk-in patient is added)
  Future<BillRx?> createPreConsultationBill({
    required PatientRx patient,
    required String doctorName,
    required String doctorSpecialty,
    required String dateYMD,
    String? visitId,
    double registrationFee = 200.0,
  }) async {
    if (patient.registrationFeeBilled) return null;

    final billId = await _billingService.generateNextBillId(dateYMD);
    final now = DateTime.now();

    final item = BillLineItem(
      id: 'ITEM_REG_${now.millisecondsSinceEpoch}',
      category: BillCategory.registration,
      name: 'First Visit Registration',
      amount: registrationFee,
      isCustom: false,
    );

    final bill = BillRx(
      id: billId,
      visitId: visitId,
      patientId: patient.id,
      patientName: patient.name,
      patientPhone: patient.phone,
      doctorName: doctorName,
      doctorSpecialty: doctorSpecialty,
      date: dateYMD,
      items: [item],
      totalAmount: registrationFee,
      paymentStatus: PaymentStatus.pending,
      isPreConsultation: true,
      isSeenByReceptionist: true,
      createdAt: now,
      createdByRole: 'receptionist',
      billSource: 'receptionist_created',
      reviewStatus: 'none',
      storedInPatient: true,
    );

    await _billingService.createBill(bill);
    await _patientsRepo.markRegistrationFeeBilled(patient.id);
    return bill;
  }

  /// B. Post-prescription bill (doctor side event)
  Future<BillRx> createBillFromPrescription({
    required String prescriptionId,
    required String patientId,
    required String patientName,
    required String patientPhone,
    required String doctorName,
    required String doctorSpecialty,
    required String dateYMD,
    String? visitId,
    required List<BillLineItem> items,
  }) async {
    final patient = await _patientsRepo.getById(patientId);
    final bool regAlreadyBilled = patient?.registrationFeeBilled ?? false;

    // Filter out registration item if already billed
    final filteredItems = items.where((it) {
      if (it.category == BillCategory.registration && regAlreadyBilled) {
        return false;
      }
      return true;
    }).toList();

    double total = 0;
    for (final it in filteredItems) {
      total += it.amount;
    }

    final billId = await _billingService.generateNextBillId(dateYMD);
    final now = DateTime.now();

    final bill = BillRx(
      id: billId,
      visitId: visitId,
      prescriptionId: prescriptionId,
      patientId: patientId,
      patientName: patientName,
      patientPhone: patientPhone,
      doctorName: doctorName,
      doctorSpecialty: doctorSpecialty,
      date: dateYMD,
      items: filteredItems,
      totalAmount: double.parse(total.toStringAsFixed(2)),
      paymentStatus: PaymentStatus.pending,
      isPreConsultation: false,
      isSeenByReceptionist: false, // will show badge to receptionist
      createdAt: now,
      createdByRole: 'doctor',
      billSource: 'rx_generated',
      reviewStatus: 'none',
      storedInPatient: true,
    );

    await _billingService.createBill(bill);

    // If registration was included, mark patient as billed
    final hasReg = filteredItems.any((i) => i.category == BillCategory.registration);
    if (hasReg) {
      await _patientsRepo.markRegistrationFeeBilled(patientId);
    }

    return bill;
  }

  /// Formats SMS receipt text for patient
  String formatSmsReceipt(BillRx bill) {
    final dateDisplay = DateFormat('d MMM').format(DateTime.tryParse(bill.date) ?? DateTime.now());
    final buffer = StringBuffer('ILAR Clinic. Bill ${bill.id}, $dateDisplay. ');

    final itemsToShow = bill.items.take(4).toList();
    final parts = itemsToShow.map((item) {
      final amt = item.amount.toStringAsFixed(item.amount.truncateToDouble() == item.amount ? 0 : 2);
      return '${item.name} Rs.$amt';
    }).toList();

    if (bill.items.length > 4) {
      final remaining = bill.items.length - 4;
      parts.add('+$remaining more');
    }

    buffer.write(parts.join(', '));
    final totalStr = bill.totalAmount.toStringAsFixed(bill.totalAmount.truncateToDouble() == bill.totalAmount ? 0 : 2);
    buffer.write('. Total Rs.$totalStr.');

    if (bill.isPaid) {
      final methodStr = switch (bill.paymentMethod) {
        PaymentMethod.cash => 'Cash',
        PaymentMethod.upi => 'UPI',
        PaymentMethod.card => 'Card',
        _ => 'Payment completed',
      };
      buffer.write(' Paid by $methodStr. Thank you.');
    } else {
      buffer.write(' Payment pending.');
    }

    return buffer.toString();
  }
}

final billingProvider = Provider<BillingProvider>((ref) {
  final service = ref.watch(billingServiceProvider);
  final patientsRepo = ref.watch(patientsRepositoryProvider);
  return BillingProvider(service, patientsRepo);
});

