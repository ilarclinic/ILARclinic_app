import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'firestore_collections.dart';
import 'notification_service.dart';

enum AccountDeletionPhase {
  active,
  pendingRecovery,
  expiredReadyToPurge,
}

class AccountDeletionStatus {
  final AccountDeletionPhase phase;
  final DateTime? scheduledDeletionAt;
  final int daysRemaining;

  const AccountDeletionStatus({
    required this.phase,
    this.scheduledDeletionAt,
    this.daysRemaining = 0,
  });

  bool get isActive => phase == AccountDeletionPhase.active;
  bool get isPendingRecovery => phase == AccountDeletionPhase.pendingRecovery;
  bool get isExpiredReadyToPurge =>
      phase == AccountDeletionPhase.expiredReadyToPurge;
}

/// Manages Instagram-style 30-day scheduled patient account deletion,
/// login recovery within 30 days, and permanent purge after 30 days.
class AccountDeletionService {
  static const int gracePeriodDays = 30;

  static final AccountDeletionService _instance =
      AccountDeletionService._internal();
  factory AccountDeletionService() => _instance;
  AccountDeletionService._internal();

  FirebaseFirestore? get _safeFirestore {
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  FirebaseAuth? get _safeAuth {
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  static String _last10(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= 10) {
      return digits.substring(digits.length - 10);
    }
    return digits;
  }

  static DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return raw;
    if (raw.runtimeType.toString() == 'Timestamp') {
      try {
        return (raw as dynamic).toDate() as DateTime;
      } catch (_) {}
    }
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  /// Pure evaluator for a Firestore `/users/{uid}` profile map.
  static AccountDeletionStatus evaluateProfile(
    Map<String, dynamic>? profile, {
    DateTime? now,
  }) {
    if (profile == null) {
      return const AccountDeletionStatus(phase: AccountDeletionPhase.active);
    }

    final status = (profile['accountStatus'] as String? ?? 'active').trim();
    if (status != 'pending_deletion') {
      return const AccountDeletionStatus(phase: AccountDeletionPhase.active);
    }

    final current = now ?? DateTime.now();
    final scheduled = _parseDate(profile['scheduledDeletionAt']);
    if (scheduled == null) {
      return const AccountDeletionStatus(
        phase: AccountDeletionPhase.expiredReadyToPurge,
      );
    }

    if (!current.isBefore(scheduled)) {
      return AccountDeletionStatus(
        phase: AccountDeletionPhase.expiredReadyToPurge,
        scheduledDeletionAt: scheduled,
        daysRemaining: 0,
      );
    }

    final diffHours = scheduled.difference(current).inHours;
    final daysLeft = (diffHours / 24).ceil().clamp(1, gracePeriodDays);
    return AccountDeletionStatus(
      phase: AccountDeletionPhase.pendingRecovery,
      scheduledDeletionAt: scheduled,
      daysRemaining: daysLeft,
    );
  }

  @visibleForTesting
  static Map<String, dynamic> buildScheduledDeletionFields({DateTime? now}) {
    final requested = now ?? DateTime.now();
    final scheduled = requested.add(const Duration(days: gracePeriodDays));
    return {
      'accountStatus': 'pending_deletion',
      'deletionRequestedAt': requested.toIso8601String(),
      'scheduledDeletionAt': scheduled.toIso8601String(),
    };
  }

  @visibleForTesting
  static Map<String, dynamic> buildRestoredFields() {
    return {
      'accountStatus': 'active',
      'deletionRequestedAt': null,
      'scheduledDeletionAt': null,
    };
  }

  /// Schedules the patient account for permanent deletion in 30 days.
  /// Returns the scheduled deletion [DateTime].
  Future<DateTime> scheduleAccountDeletion({
    required String phone,
    String? uid,
    DateTime? now,
  }) async {
    final current = now ?? DateTime.now();
    final fields = buildScheduledDeletionFields(now: current);
    final scheduled =
        DateTime.parse(fields['scheduledDeletionAt'] as String);

    final firestore = _safeFirestore;
    if (firestore != null) {
      try {
        final targetRefs = await _findMatchingUserDocs(
          firestore: firestore,
          phone: phone,
          uid: uid,
        );
        final batch = firestore.batch();
        for (final ref in targetRefs) {
          batch.set(ref, fields, SetOptions(merge: true));
        }
        if (targetRefs.isNotEmpty) {
          await batch.commit();
        }
      } catch (e) {
        debugPrint('scheduleAccountDeletion Firestore notice: $e');
      }
    }

    await NotificationService().clearOnSignOut();
    return scheduled;
  }

  /// Cancels pending deletion and restores the patient account to active.
  Future<void> restoreAccount({
    required String phone,
    String? uid,
  }) async {
    final firestore = _safeFirestore;
    if (firestore == null) return;

    try {
      final fields = buildRestoredFields();
      final targetRefs = await _findMatchingUserDocs(
        firestore: firestore,
        phone: phone,
        uid: uid,
      );
      final batch = firestore.batch();
      for (final ref in targetRefs) {
        batch.set(ref, fields, SetOptions(merge: true));
      }
      if (targetRefs.isNotEmpty) {
        await batch.commit();
      }
    } catch (e) {
      debugPrint('restoreAccount Firestore notice: $e');
    }
  }

  /// Permanently purges an expired portal account after the 30-day window.
  Future<void> permanentlyPurgeExpiredAccount({
    required String phone,
    String? uid,
  }) async {
    final firestore = _safeFirestore;
    final last10 = _last10(phone);

    if (firestore != null) {
      try {
        final batch = firestore.batch();

        // 1. Delete /users/{uid} portal docs
        final userRefs = await _findMatchingUserDocs(
          firestore: firestore,
          phone: phone,
          uid: uid,
        );
        for (final ref in userRefs) {
          batch.delete(ref);
        }

        // 2. Delete patient-targeted notifications
        if (last10.isNotEmpty) {
          final notifSnap = await firestore
              .collection(FirestoreCollections.notifications)
              .where('recipientRole', isEqualTo: 'patient')
              .get();
          for (final doc in notifSnap.docs) {
            final rId = (doc.data()['recipientId'] as String? ?? '');
            if (_last10(rId) == last10) {
              batch.delete(doc.reference);
            }
          }

          // 3. Deactivate portal account flag on /patients while retaining statutory clinical charts
          final patientSnap = await firestore
              .collection(FirestoreCollections.patients)
              .get();
          for (final doc in patientSnap.docs) {
            final pPhone = (doc.data()['phone'] as String? ?? '');
            if (_last10(pPhone) == last10) {
              batch.set(
                doc.reference,
                {
                  'portalAccountDeleted': true,
                  'portalDeletedAt': FieldValue.serverTimestamp(),
                },
                SetOptions(merge: true),
              );
            }
          }
        }

        await batch.commit();
      } catch (e) {
        debugPrint('permanentlyPurgeExpiredAccount Firestore notice: $e');
      }
    }

    await NotificationService().clearOnSignOut();

    try {
      await _safeAuth?.currentUser?.delete();
    } catch (e) {
      debugPrint('FirebaseAuth delete notice: $e');
    }
  }

  Future<List<DocumentReference<Map<String, dynamic>>>> _findMatchingUserDocs({
    required FirebaseFirestore firestore,
    required String phone,
    String? uid,
  }) async {
    final refs = <String, DocumentReference<Map<String, dynamic>>>{};
    final last10 = _last10(phone);

    if (uid != null && uid.trim().isNotEmpty) {
      final docRef =
          firestore.collection(FirestoreCollections.users).doc(uid.trim());
      refs[docRef.id] = docRef;
    }

    if (last10.isNotEmpty) {
      final snap =
          await firestore.collection(FirestoreCollections.users).get();
      for (final doc in snap.docs) {
        final data = doc.data();
        final role = data['role'] as String? ?? 'patient';
        final docPhone = data['phone'] as String? ?? '';
        if (role == 'patient' && _last10(docPhone) == last10) {
          refs[doc.id] = doc.reference;
        }
      }
    }

    return refs.values.toList();
  }
}
