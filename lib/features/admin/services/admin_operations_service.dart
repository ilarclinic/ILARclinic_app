import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../core/models/appointment_model.dart';
import '../../../core/models/clinic_info_config.dart';
import '../../../core/providers/session_provider.dart';
import '../../../core/services/firestore_collections.dart';
import '../../../receptionist/data/models/patient_rx.dart';

/// Backend operations invoked by the Super Admin Console.
class AdminOperationsService {
  final FirebaseFirestore _firestore;

  AdminOperationsService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Normalizes a phone number to its last 10 digits for cross-format matching.
  static String last10Digits(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 10) {
      return digits.substring(digits.length - 10);
    }
    return digits;
  }

  /// Returns true when [candidatePhone] matches [targetPhone] by last 10 digits.
  static bool phonesMatch(String candidatePhone, String targetPhone) {
    final a = last10Digits(candidatePhone);
    final b = last10Digits(targetPhone);
    return a.isNotEmpty && b.isNotEmpty && a == b;
  }

  Future<void> _writeAuditLog(Map<String, dynamic> payload) async {
    try {
      await _firestore.collection('audit_logs').add({
        ...payload,
        'adminPhone': SessionNotifier.adminPhoneE164,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Audit log notice: $e');
    }
  }

  Future<void> saveClinicInfo(ClinicInfoConfig config) async {
    final batch = _firestore.batch();
    final ref = _firestore
        .collection(FirestoreCollections.clinicConfig)
        .doc('clinic_info');
    batch.set(ref, {
      ...config.toJson(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': SessionNotifier.adminPhoneE164,
    }, SetOptions(merge: true));

    // Mirror to clinic_config/default so Doctor & Receptionist clinicConfigStreamProvider
    // reflects Admin changes in real time across all screens and PDFs.
    final defaultRef = _firestore
        .collection(FirestoreCollections.clinicConfig)
        .doc('default');
    batch.set(defaultRef, {
      'email': config.clinicEmail,
      'phone': config.receptionPhone,
      'receptionPhone': config.receptionPhone,
      'whatsappPhone': config.whatsappPhone,
      'timings': config.timings,
      'address': config.address,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await batch.commit();

    await _writeAuditLog({
      'action': 'CLINIC_INFO_UPDATED',
      'email': config.clinicEmail,
      'receptionPhone': config.receptionPhone,
      'whatsappPhone': config.whatsappPhone,
    });
  }

  Future<void> saveLegalDocuments(LegalDocumentsConfig config) async {
    final ref = _firestore
        .collection(FirestoreCollections.clinicConfig)
        .doc('legal_documents');
    await ref.set({
      ...config.toJson(),
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': SessionNotifier.adminPhoneE164,
    }, SetOptions(merge: true));

    await _writeAuditLog({
      'action': 'LEGAL_DOCUMENTS_UPDATED',
      'lastUpdated': config.lastUpdated,
    });
  }

  /// Permanently deletes a patient and all associated clinic records from Firebase.
  Future<int> deletePatientCompletely(PatientRx patient) async {
    int deletedCount = 0;
    final refsToDelete = <DocumentReference<Map<String, dynamic>>>[];

    refsToDelete.add(
      _firestore.collection(FirestoreCollections.patients).doc(patient.id),
    );

    // 1. Users collection matching phone
    final usersSnap =
        await _firestore.collection(FirestoreCollections.users).get();
    for (final doc in usersSnap.docs) {
      final phone = doc.data()['phone']?.toString() ?? doc.id;
      if (phonesMatch(phone, patient.phone) || doc.id == patient.id) {
        refsToDelete.add(doc.reference);
      }
    }

    // 2. Appointments matching patientPhone
    final aptSnap =
        await _firestore.collection(FirestoreCollections.appointments).get();
    for (final doc in aptSnap.docs) {
      final phone = doc.data()['patientPhone']?.toString() ?? '';
      if (phonesMatch(phone, patient.phone)) {
        refsToDelete.add(doc.reference);
      }
    }

    // 3. Visits matching patientId or phone
    final visitsSnap =
        await _firestore.collection(FirestoreCollections.visits).get();
    for (final doc in visitsSnap.docs) {
      final d = doc.data();
      if (d['patientId'] == patient.id ||
          phonesMatch(d['phone']?.toString() ?? '', patient.phone)) {
        refsToDelete.add(doc.reference);
      }
    }

    // 4. Prescriptions matching patientId or patientPhone
    final rxSnap =
        await _firestore.collection(FirestoreCollections.prescriptions).get();
    for (final doc in rxSnap.docs) {
      final d = doc.data();
      if (d['patientId'] == patient.id ||
          phonesMatch(d['patientPhone']?.toString() ?? '', patient.phone)) {
        refsToDelete.add(doc.reference);
      }
    }

    // 5. Bills matching patientId or patientPhone
    final billsSnap =
        await _firestore.collection(FirestoreCollections.bills).get();
    for (final doc in billsSnap.docs) {
      final d = doc.data();
      if (d['patientId'] == patient.id ||
          phonesMatch(d['patientPhone']?.toString() ?? '', patient.phone)) {
        refsToDelete.add(doc.reference);
      }
    }

    // 6. Notifications matching recipientId (patient phone)
    final notifSnap =
        await _firestore.collection(FirestoreCollections.notifications).get();
    for (final doc in notifSnap.docs) {
      final d = doc.data();
      if (d['recipientRole'] == 'patient' &&
          phonesMatch(d['recipientId']?.toString() ?? '', patient.phone)) {
        refsToDelete.add(doc.reference);
      }
    }

    // 7. FCM tokens matching recipientId
    final fcmSnap =
        await _firestore.collection(FirestoreCollections.fcmTokens).get();
    for (final doc in fcmSnap.docs) {
      final d = doc.data();
      if (d['role'] == 'patient' &&
          phonesMatch(d['recipientId']?.toString() ?? '', patient.phone)) {
        refsToDelete.add(doc.reference);
      }
    }

    // Commit in chunks of 400 to stay safely under Firestore's 500-op batch limit
    for (int i = 0; i < refsToDelete.length; i += 400) {
      final chunk = refsToDelete.sublist(
        i,
        (i + 400) > refsToDelete.length ? refsToDelete.length : (i + 400),
      );
      final batch = _firestore.batch();
      for (final ref in chunk) {
        batch.delete(ref);
      }
      await batch.commit();
      deletedCount += chunk.length;
    }

    try {
      await _firestore.collection('audit_logs').add({
        'action': 'ADMIN_DELETED_PATIENT',
        'patientId': patient.id,
        'patientName': patient.name,
        'deletedDocs': deletedCount,
        'adminPhone': SessionNotifier.adminPhoneE164,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Audit log notice: $e');
    }

    return deletedCount;
  }

  /// Updates an appointment and its mirrored visit document in Firestore.
  Future<void> updateAppointment(Appointment updated) async {
    final batch = _firestore.batch();
    final aptRef = _firestore
        .collection(FirestoreCollections.appointments)
        .doc(updated.id);

    batch.set(aptRef, {
      ...updated.toJson(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    final visitRef = _firestore
        .collection(FirestoreCollections.visits)
        .doc('visit_${updated.id}');
    batch.set(visitRef, {
      'date': DateFormat('yyyy-MM-dd').format(updated.dateTime),
      'slotStart': updated.dateTime.toIso8601String(),
      'doctorId': updated.doctor.id,
      'doctorName': updated.doctor.name,
      'clinicLocation': updated.locationName,
      'status': updated.status.name,
      'cancelReason': updated.cancelReason,
      'chiefComplaint': updated.reasonForVisit ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await batch.commit();

    await _writeAuditLog({
      'action': 'ADMIN_UPDATED_APPOINTMENT',
      'appointmentId': updated.id,
      'bookingRef': updated.bookingRef,
      'status': updated.status.name,
    });
  }

  /// Deletes an appointment and its mirrored visit document from Firestore.
  Future<void> deleteAppointment(Appointment apt) async {
    final batch = _firestore.batch();
    batch.delete(
      _firestore.collection(FirestoreCollections.appointments).doc(apt.id),
    );
    batch.delete(
      _firestore.collection(FirestoreCollections.visits).doc('visit_${apt.id}'),
    );
    await batch.commit();

    await _writeAuditLog({
      'action': 'ADMIN_DELETED_APPOINTMENT',
      'appointmentId': apt.id,
      'bookingRef': apt.bookingRef,
      'patientName': apt.patientName,
    });
  }
}
