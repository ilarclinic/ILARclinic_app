import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/catalogue/medicines_catalogue_data.dart';
import '../data/models/bell_call_rx.dart';
import '../data/models/doctor_clinic_rx.dart';
import '../data/models/doctor_unavailability_rx.dart';
import '../data/models/medicine_rx.dart';
import '../data/models/prescription_rx.dart';
import '../data/repositories/bell_calls_repository.dart';
import '../data/repositories/doctor_clinics_repository.dart';
import '../data/repositories/doctor_unavailability_repository.dart';
import '../data/repositories/medicines_repository.dart';
import '../data/repositories/firestore_bell_calls_repository.dart';
import '../data/repositories/firestore_doctor_clinics_repository.dart';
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

final doctorClinicsRepositoryProvider =
    Provider<DoctorClinicsRepository>((ref) {
  return FirestoreDoctorClinicsRepository();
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

final currentDoctorClinicsStreamProvider =
    StreamProvider<List<DoctorClinicRx>>((ref) {
  final currentDoctor = ref.watch(doctorSessionProvider);
  return ref
      .watch(doctorClinicsRepositoryProvider)
      .watchClinicsForDoctor(currentDoctor.id);
});

final doctorClinicsByIdStreamProvider =
    StreamProvider.family<List<DoctorClinicRx>, String>((ref, doctorId) {
  return ref
      .watch(doctorClinicsRepositoryProvider)
      .watchClinicsForDoctor(doctorId);
});

final allDoctorsClinicsStreamProvider =
    StreamProvider<List<DoctorClinicRx>>((ref) {
  return ref.watch(doctorClinicsRepositoryProvider).watchAllClinics();
});

// ── Medicines Catalogue & Unified Inventory ──────────────────────────────────

/// Background isolate parser for the expanded 11,500+ medicine catalogue JSON.
List<MedicineRx> parseMedicinesCatalogueJson(String rawJson) {
  final decoded = jsonDecode(rawJson);
  if (decoded is List) {
    return decoded
        .whereType<Map>()
        .map((item) => MedicineRx.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }
  return const [];
}

/// Asynchronously loads and parses the full 7,100+ generic / 24,400+ brand
/// medicine catalogue from assets/data/medicines_catalogue.json off the UI thread.
final medicinesCatalogueAsyncProvider =
    FutureProvider<List<MedicineRx>>((ref) async {
  try {
    final jsonStr =
        await rootBundle.loadString('assets/data/medicines_catalogue.json');
    if (jsonStr.isNotEmpty) {
      return await compute(parseMedicinesCatalogueJson, jsonStr);
    }
  } catch (e) {
    debugPrint('Asset medicines catalogue fallback notice: $e');
  }
  try {
    return await compute(parseMedicinesCatalogueJson, kMedicinesCatalogueJson);
  } catch (_) {
    return const [];
  }
});

/// Local medicines catalogue parsed from asset (with instant fallback).
final medicinesCatalogueProvider = Provider<List<MedicineRx>>((ref) {
  final asyncVal = ref.watch(medicinesCatalogueAsyncProvider);
  if (asyncVal.hasValue && (asyncVal.value?.isNotEmpty ?? false)) {
    return asyncVal.value!;
  }
  try {
    return parseMedicinesCatalogueJson(kMedicinesCatalogueJson);
  } catch (_) {
    return const [];
  }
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

/// Pre-indexed Generic Name -> Matching Brands lookup map for instant Rx & Pharmacy suggestions.
final genericToBrandsMapProvider =
    Provider<Map<String, List<MedicineRx>>>((ref) {
  final allMeds = ref.watch(allMedicinesWithCatalogueProvider);
  final map = <String, List<MedicineRx>>{};
  for (final med in allMeds) {
    final key = med.genericName.trim().toLowerCase();
    if (key.isEmpty) continue;
    (map[key] ??= []).add(med);
  }
  return map;
});

/// Cached deduplicated brand names for instant Pharmacy autocomplete without per-keystroke allocations.
final allMedicineBrandNamesProvider = Provider<List<String>>((ref) {
  final allMeds = ref.watch(allMedicinesWithCatalogueProvider);
  final seen = <String>{};
  final result = <String>[];
  for (final m in allMeds) {
    final name = m.brandName.trim();
    if (name.isEmpty) continue;
    if (seen.add(name.toLowerCase())) {
      result.add(name);
    }
  }
  return result;
});

/// Cached deduplicated generic names for instant Pharmacy autocomplete.
final allMedicineGenericNamesProvider = Provider<List<String>>((ref) {
  final allMeds = ref.watch(allMedicinesWithCatalogueProvider);
  final seen = <String>{};
  final result = <String>[];
  for (final m in allMeds) {
    final name = m.genericName.trim();
    if (name.isEmpty) continue;
    if (seen.add(name.toLowerCase())) {
      result.add(name);
    }
  }
  return result;
});

/// Fast hyphen/space-tolerant text matcher shared across Rx and Pharmacy search.
/// Avoids RegExp work per item unless query spacing/hyphens actually require fallback.
bool medicineTextMatches(
  String lowerText,
  String lowerQuery, {
  required bool prefixOnly,
}) {
  if (prefixOnly) {
    if (lowerText.startsWith(lowerQuery)) return true;
    if (lowerQuery.contains(' ') && lowerText.contains('-')) {
      return lowerText.replaceAll('-', ' ').startsWith(lowerQuery);
    }
    if (lowerQuery.contains('-') && lowerText.contains(' ')) {
      return lowerText.replaceAll(' ', '-').startsWith(lowerQuery);
    }
    return false;
  }
  if (lowerText.contains(lowerQuery)) return true;
  if (lowerQuery.contains(' ') && lowerText.contains('-')) {
    return lowerText.replaceAll('-', ' ').contains(lowerQuery);
  }
  if (lowerQuery.contains('-') && lowerText.contains(' ')) {
    return lowerText.replaceAll(' ', '-').contains(lowerQuery);
  }
  return false;
}

