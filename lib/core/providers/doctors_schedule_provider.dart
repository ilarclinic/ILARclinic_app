import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../doctor/providers/doctor_providers.dart';
import '../data/doctors_data.dart';
import '../models/doctor_model.dart';
import '../services/firestore_collections.dart';

/// Streams Admin-added extra doctors from Firestore `/doctors`.
final extraDoctorsStreamProvider = StreamProvider<List<Doctor>>((ref) async* {
  try {
    yield* FirebaseFirestore.instance
        .collection(FirestoreCollections.doctors)
        .snapshots()
        .map((snap) {
      return snap.docs.map((doc) {
        final data = doc.data();
        return Doctor.fromJson({...data, 'id': doc.id});
      }).toList();
    }).handleError((e) {
      debugPrint('extraDoctorsStreamProvider error: $e');
    });
  } catch (e) {
    debugPrint('extraDoctorsStreamProvider init notice: $e');
    yield const [];
  }
});

/// Pure helper merging core specialists with Admin-added extra doctors and
/// their live configured clinic sessions.
List<Doctor> mergeLiveDoctors({
  required List<Doctor> baseDoctors,
  required List<Doctor> extraDoctors,
  required List<dynamic> allClinics,
}) {
  final seenIds = <String>{};
  final combined = <Doctor>[];

  for (final doc in baseDoctors) {
    if (seenIds.add(doc.id)) {
      combined.add(doc);
    }
  }
  for (final doc in extraDoctors) {
    if (!doc.isActive) continue;
    if (seenIds.add(doc.id)) {
      combined.add(doc);
    }
  }

  return combined.map((baseDoc) {
    final docClinics = allClinics
        .where((c) => (c as dynamic).doctorId == baseDoc.id)
        .map<DoctorSession>((c) => (c as dynamic).toDoctorSession() as DoctorSession)
        .toList();

    return Doctor(
      id: baseDoc.id,
      name: baseDoc.name,
      roleTag: baseDoc.roleTag,
      specialty: baseDoc.specialty,
      specialtySubtitle: baseDoc.specialtySubtitle,
      initials: baseDoc.initials,
      credentials: baseDoc.credentials,
      shortBio: baseDoc.shortBio,
      photoAsset: baseDoc.photoAsset,
      phone: baseDoc.phone,
      isActive: baseDoc.isActive,
      isCore: baseDoc.isCore,
      schedule: docClinics,
    );
  }).toList();
}

/// Combines core + Admin-added doctor profiles with live Firestore-configured
/// clinics, days, and consultation timings.
final liveDoctorsProvider = Provider<List<Doctor>>((ref) {
  final allClinics = ref.watch(allDoctorsClinicsStreamProvider).valueOrNull ?? [];
  final extraDoctors = ref.watch(extraDoctorsStreamProvider).valueOrNull ?? [];

  return mergeLiveDoctors(
    baseDoctors: DoctorsData.all,
    extraDoctors: extraDoctors,
    allClinics: allClinics,
  );
});

/// Returns a specific doctor with their live configured clinic schedule.
final liveDoctorByIdProvider = Provider.family<Doctor, String>((ref, doctorId) {
  final doctors = ref.watch(liveDoctorsProvider);
  return doctors.firstWhere(
    (d) => d.id == doctorId,
    orElse: () => DoctorsData.findById(doctorId) ?? DoctorsData.ramprasath,
  );
});
