import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/clinic_info_config.dart';
import '../services/firestore_collections.dart';

/// Real-time stream of `clinic_config/clinic_info` (email, WhatsApp, call desk, timings, address).
final clinicInfoStreamProvider = StreamProvider<ClinicInfoConfig>((ref) {
  try {
    return FirebaseFirestore.instance
        .collection(FirestoreCollections.clinicConfig)
        .doc('clinic_info')
        .snapshots()
        .map((snap) {
      if (snap.exists && snap.data() != null) {
        return ClinicInfoConfig.fromJson(snap.data()!);
      }
      return const ClinicInfoConfig();
    }).handleError((e) {
      debugPrint('clinicInfoStreamProvider error: $e');
    });
  } catch (e) {
    debugPrint('clinicInfoStreamProvider init error: $e');
    return Stream.value(const ClinicInfoConfig());
  }
});

/// Real-time stream of `clinic_config/legal_documents` (Privacy, Data Usage, Terms).
final legalDocumentsStreamProvider = StreamProvider<LegalDocumentsConfig>((ref) {
  try {
    return FirebaseFirestore.instance
        .collection(FirestoreCollections.clinicConfig)
        .doc('legal_documents')
        .snapshots()
        .map((snap) {
      if (snap.exists && snap.data() != null) {
        return LegalDocumentsConfig.fromJson(snap.data()!);
      }
      return const LegalDocumentsConfig();
    }).handleError((e) {
      debugPrint('legalDocumentsStreamProvider error: $e');
    });
  } catch (e) {
    debugPrint('legalDocumentsStreamProvider init error: $e');
    return Stream.value(const LegalDocumentsConfig());
  }
});
