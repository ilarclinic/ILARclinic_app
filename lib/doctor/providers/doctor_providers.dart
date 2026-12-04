import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/catalogue/medicines_catalogue_data.dart';
import '../data/models/bell_call_rx.dart';
import '../data/models/doctor_unavailability_rx.dart';
import '../data/models/medicine_rx.dart';
import '../data/models/prescription_rx.dart';
import '../data/repositories/bell_calls_repository.dart';
import '../data/repositories/doctor_unavailability_repository.dart';
import '../data/repositories/medicines_repository.dart';
import '../data/repositories/firestore_bell_calls_repository.dart';
import '../data/repositories/firestore_doctor_unavailability_repository.dart';
import '../data/repositories/firestore_medicines_repository.dart';
import '../data/repositories/firestore_prescriptions_repository.dart';
import '../data/repositories/prescriptions_repository.dart';
import 'doctor_session_provider.dart';

// ── Repositories ─────────────────────────────────────────────────────────────

final prescriptionsRepositoryProvider = Provider<PrescriptionsRepository>((ref) {
  return FirestorePrescriptionsRepository();
});

final medicinesRepositoryProvider = Provider<MedicinesRepository>((ref) {
  return FirestoreMedicinesRepository();
});

final bellCallsRepositoryProvider = Provider<BellCallsRepository>((ref) {
  return FirestoreBellCallsRepository();
});

final doctorUnavailabilityRepositoryProvider =
    Provider<DoctorUnavailabilityRepository>((ref) {
  return FirestoreDoctorUnavailabilityRepository();
});

// ── Streams ──────────────────────────────────────────────────────────────────

final prescriptionsStreamProvider = StreamProvider<List<PrescriptionRx>>((ref) {
  return ref.watch(prescriptionsRepositoryProvider).watchPrescriptions();
});

final medicinesStreamProvider = StreamProvider<List<MedicineRx>>((ref) {
  return ref.watch(medicinesRepositoryProvider).watchMedicines();
});

final activeBellCallStreamProvider = StreamProvider<BellCallRx?>((ref) {
  return ref.watch(bellCallsRepositoryProvider).watchActiveBellCall();
});

final doctorUnavailabilityStreamProvider =
    StreamProvider<List<DoctorUnavailabilityRx>>((ref) {
  final currentDoctor = ref.watch(doctorSessionProvider);
  return ref
      .watch(doctorUnavailabilityRepositoryProvider)
      .watchUnavailability(currentDoctor.id);
});

final doctorUnavailabilityByDocIdProvider =
    StreamProvider.family<List<DoctorUnavailabilityRx>, String>((ref, doctorId) {
  return ref
      .watch(doctorUnavailabilityRepositoryProvider)
      .watchUnavailability(doctorId);
});

// ── Medicines Catalogue & Unified Inventory ──────────────────────────────────

/// Local medicines catalogue parsed from JSON (read-only reference)
final medicinesCatalogueProvider = Provider<List<MedicineRx>>((ref) {
  try {
    final decoded = jsonDecode(kMedicinesCatalogueJson);
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((item) => MedicineRx.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
  } catch (e) {
    // Retains empty list on fallback
  }
  return const [];
});

/// Combined list: clinic's active inventory (from Firestore) + local catalogue reference.
/// Inventory items take precedence; deduplicated by brandName.
final allMedicinesWithCatalogueProvider = Provider<List<MedicineRx>>((ref) {
  final clinicMeds = ref.watch(medicinesStreamProvider).value ?? [];
  final catalogue = ref.watch(medicinesCatalogueProvider);
  if (clinicMeds.isEmpty) return catalogue;
  final clinicBrandSet =
      clinicMeds.map((m) => m.brandName.trim().toLowerCase()).toSet();
  final dedupedCatalogue = catalogue.where(
    (c) => !clinicBrandSet.contains(c.brandName.trim().toLowerCase()),
  );
  return [...clinicMeds, ...dedupedCatalogue];
});

