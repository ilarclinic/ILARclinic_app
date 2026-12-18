import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../doctor/data/models/prescription_rx.dart';
import '../../receptionist/data/models/bill_rx.dart';
import '../../receptionist/providers/receptionist_providers.dart';
import '../models/record_model.dart';
import '../services/firestore_collections.dart';
import 'session_provider.dart';
import 'user_provider.dart';

/// Provider for digital prescriptions.
class PrescriptionsNotifier extends StateNotifier<List<Prescription>> {
  PrescriptionsNotifier() : super([]);

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _rxSub;

  @override
  void dispose() {
    _rxSub?.cancel();
    super.dispose();
  }

  void addPrescription(Prescription prescription) {
    state = [prescription, ...state];
  }

  void _processSnapshots(
    QuerySnapshot<Map<String, dynamic>> snap,
    String last10,
    String normalizedPhone,
    String patientName,
  ) {
    final list = <Prescription>[];
    for (final doc in snap.docs) {
      final data = doc.data();
      final pPhone = (data['patientPhone'] as String? ?? '').replaceAll(RegExp(r'[^0-9]'), '');
      final pName = (data['patientName'] as String? ?? '').toLowerCase().trim();

      final matchesPhone = last10.isNotEmpty && (pPhone.contains(last10) || data['patientPhone'] == normalizedPhone);
      final matchesName = patientName.trim().isNotEmpty && pName == patientName.toLowerCase().trim();

      if (matchesPhone || matchesName) {
        final rx = PrescriptionRx.fromJson(data);
        // Only prescriptions that have been finalized and sent are visible to the patient.
        // If the doctor has retracted/undone the prescription, it is hidden until re-sent.
        if (!rx.isSent) continue;
        list.add(Prescription(
          id: rx.id,
          doctorName: rx.doctorName,
          specialty: rx.doctorSpecialty,
          issuedAt: rx.createdAt,
          diagnosis: rx.diagnosis,
          medicineCount: rx.medicines.length,
          pdfPath: '',
          doctorPhotoAsset: rx.doctorId == 'anuradha'
              ? 'assets/docphoto/anuradhapfp.jpeg'
              : 'assets/docphoto/ramprasathpfp.jpeg',
          doctorInitials: rx.doctorId == 'anuradha' ? 'LA' : 'DR',
          patientName: rx.patientName,
          patientGender: rx.patientGender,
          rawRx: rx,
        ));
      }
    }

    list.sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
    state = list;
    debugPrint('Live streamed ${list.length} prescriptions for $normalizedPhone / $patientName');
  }

  /// Loads prescriptions from Firestore for the given patient (by phone or name)
  /// and listens to real-time changes (< 2s)
  Future<void> loadForPatient(String rawPhone, {String patientName = ''}) async {
    final cleanDigits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final last10 = cleanDigits.length >= 10
        ? cleanDigits.substring(cleanDigits.length - 10)
        : cleanDigits;
    final normalizedPhone = '+91$last10';

    try {
      final snap = await FirebaseFirestore.instance
          .collection(FirestoreCollections.prescriptions)
          .get();
      _processSnapshots(snap, last10, normalizedPhone, patientName);

      _rxSub?.cancel();
      _rxSub = FirebaseFirestore.instance
          .collection(FirestoreCollections.prescriptions)
          .snapshots()
          .listen((snapshot) {
        _processSnapshots(snapshot, last10, normalizedPhone, patientName);
      }, onError: (e) {
        debugPrint('Prescriptions real-time stream notice: $e');
      });
    } catch (e) {
      debugPrint('PrescriptionsNotifier loadForPatient error: $e');
    }
  }

  void syncFromRx(List<PrescriptionRx> list) {
    final converted = list.where((p) => p.isSent).map((rx) {
      return Prescription(
        id: rx.id,
        doctorName: rx.doctorName,
        specialty: rx.doctorSpecialty,
        issuedAt: rx.createdAt,
        diagnosis: rx.diagnosis,
        medicineCount: rx.medicines.length,
        pdfPath: '',
        doctorPhotoAsset: rx.doctorId == 'anuradha'
                ? 'assets/docphoto/anuradhapfp.jpeg'
                : 'assets/docphoto/ramprasathpfp.jpeg',
        doctorInitials: rx.doctorId == 'anuradha' ? 'LA' : 'DR',
        patientName: rx.patientName,
        patientGender: rx.patientGender,
        rawRx: rx,
      );
    }).toList();

    final existingIds = converted.map((c) => c.id).toSet();
    state = [...converted, ...state.where((p) => !existingIds.contains(p.id))];
  }
}

final prescriptionsProvider =
    StateNotifierProvider<PrescriptionsNotifier, List<Prescription>>((ref) {
  return PrescriptionsNotifier();
});

/// Bills explicitly sent by the doctor to the currently logged-in patient.
final patientBillsProvider = Provider<List<BillRx>>((ref) {
  final allBills = ref.watch(billsStreamProvider).valueOrNull ?? const [];
  final session = ref.watch(sessionProvider);
  final user = ref.watch(userProvider);

  final userDigits = session.phone.replaceAll(RegExp(r'[^0-9]'), '');
  final userLast10 = userDigits.length >= 10
      ? userDigits.substring(userDigits.length - 10)
      : userDigits;
  final userName = user.fullName.trim().toLowerCase();

  final matched = allBills.where((bill) {
    if (!bill.sentToPatient || bill.isRejected) return false;

    final billDigits = bill.patientPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final billLast10 = billDigits.length >= 10
        ? billDigits.substring(billDigits.length - 10)
        : billDigits;

    if (userLast10.isNotEmpty && billLast10.isNotEmpty) {
      if (userLast10 == billLast10) return true;
    }

    if (userName.isNotEmpty &&
        bill.patientName.trim().toLowerCase() == userName) {
      return true;
    }

    return false;
  }).toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  return matched;
});
