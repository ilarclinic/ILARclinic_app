import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../doctor/data/models/prescription_rx.dart';
import '../models/record_model.dart';
import '../services/firestore_collections.dart';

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

/// Provider for uploaded medical reports and lab results.
class ReportsNotifier extends StateNotifier<List<MedicalReport>> {
  ReportsNotifier() : super([]);

  /// Loads reports from Firestore medical_reports collection.
  /// If any locally displayed report is not yet saved in Firestore, it is automatically
  /// uploaded/saved to Firestore so no user uploads are lost.
  Future<void> loadForPatient(String rawPhone, {String patientId = ''}) async {
    final cleanDigits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final last10 = cleanDigits.length >= 10
        ? cleanDigits.substring(cleanDigits.length - 10)
        : cleanDigits;
    final normalizedPhone = '+91$last10';

    try {
      final snap = await FirebaseFirestore.instance
          .collection(FirestoreCollections.medicalReports)
          .get();

      final firestoreList = <MedicalReport>[];
      final firestoreIds = <String>{};

      for (final doc in snap.docs) {
        final data = doc.data();
        final rep = MedicalReport.fromJson(data);
        final pId = (rep.patientId ?? '').replaceAll(RegExp(r'[^0-9]'), '');

        final matches = (last10.isNotEmpty && pId.contains(last10)) ||
            (patientId.isNotEmpty && rep.patientId == patientId) ||
            (rep.patientId == null || rep.patientId!.isEmpty);

        if (matches) {
          firestoreList.add(rep);
          firestoreIds.add(rep.id);
        }
      }

      // Check whether currently displayed reports are missing from Firestore
      // If NOT stored, automatically back up to Firestore
      final localUnstored = state.where((local) => !firestoreIds.contains(local.id)).toList();
      if (localUnstored.isNotEmpty) {
        debugPrint('Found ${localUnstored.length} local reports not in Firestore. Syncing to Firestore...');
        for (final unsaved in localUnstored) {
          final toSave = (unsaved.patientId == null || unsaved.patientId!.isEmpty)
              ? unsaved.copyWith(patientId: normalizedPhone)
              : unsaved;
          await FirebaseFirestore.instance
              .collection(FirestoreCollections.medicalReports)
              .doc(toSave.id)
              .set(toSave.toJson(), SetOptions(merge: true));
          firestoreList.add(toSave);
          firestoreIds.add(toSave.id);
        }
      }

      firestoreList.sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
      state = firestoreList;
      debugPrint('Synchronized ${firestoreList.length} medical reports for patient');
    } catch (e) {
      debugPrint('ReportsNotifier loadForPatient error: $e');
    }
  }

  void addReport(MedicalReport report) {
    state = [report, ...state];
  }

  void updateReportProgress(String id, double progress) {
    state = [
      for (final r in state)
        if (r.id == id) r.copyWith(uploadProgress: progress) else r,
    ];
  }

  void completeUpload(String id) {
    state = [
      for (final r in state)
        if (r.id == id)
          r.copyWith(status: UploadStatus.success, uploadProgress: 1.0)
        else
          r,
    ];
  }

  void failUpload(String id) {
    state = [
      for (final r in state)
        if (r.id == id) r.copyWith(status: UploadStatus.failed) else r,
    ];
  }

  void renameReport(String id, String newName) {
    state = [
      for (final r in state)
        if (r.id == id) r.copyWith(name: newName) else r,
    ];
  }

  Future<void> deleteReport(String id) async {
    state = state.where((r) => r.id != id).toList();
    try {
      await FirebaseFirestore.instance
          .collection(FirestoreCollections.medicalReports)
          .doc(id)
          .delete();
      debugPrint('Deleted medical report $id from Firestore');
    } catch (e) {
      debugPrint('ReportsNotifier deleteReport Firestore error: $e');
    }
  }
}

final reportsProvider =
    StateNotifierProvider<ReportsNotifier, List<MedicalReport>>((ref) {
  return ReportsNotifier();
});
