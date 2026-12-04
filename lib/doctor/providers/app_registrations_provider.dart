import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/firestore_collections.dart';
import '../../receptionist/data/models/patient_rx.dart';
import '../../receptionist/providers/receptionist_providers.dart';

/// Data class representing registration counts over multiple timeframes
class AppRegistrationStats {
  final int today;
  final int thisWeek;
  final int thisMonth;
  final int past6Months;
  final int total;

  const AppRegistrationStats({
    required this.today,
    required this.thisWeek,
    required this.thisMonth,
    required this.past6Months,
    required this.total,
  });

  static const empty = AppRegistrationStats(
    today: 0,
    thisWeek: 0,
    thisMonth: 0,
    past6Months: 0,
    total: 0,
  );
}

DateTime? _parseDate(dynamic val) {
  if (val == null) return null;
  if (val is Timestamp) return val.toDate();
  if (val is DateTime) return val;
  if (val is String) return DateTime.tryParse(val);
  return null;
}

String _normalizePhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length >= 10) {
    return digits.substring(digits.length - 10);
  }
  return digits;
}

/// Real-time stream provider that calculates registered app users across
/// daily, weekly, monthly, 6-months, and total.
final appRegistrationsStatsProvider =
    StreamProvider<AppRegistrationStats>((ref) {
  final firestore = FirebaseFirestore.instance;
  final patientsList = ref.watch(patientsStreamProvider).value ?? const [];

  return firestore
      .collection(FirestoreCollections.users)
      .snapshots()
      .map<AppRegistrationStats>((userSnapshot) {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final sevenDaysAgo = now.subtract(const Duration(days: 7));
    final startOfWeek = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final thirtyDaysAgo = now.subtract(const Duration(days: 30));
    final startOfMonth = DateTime(now.year, now.month, 1);
    final sixMonthsAgo = DateTime(now.year, now.month - 6, now.day);

    // Track unique users by normalized phone or uid
    final seenKeys = <String>{};
    final userDates = <DateTime>[];

    // 1. Process documents from /users collection
    for (final doc in userSnapshot.docs) {
      final data = doc.data();
      final role = (data['role'] as String? ?? 'patient').toLowerCase();
      final isStaff = data['isStaff'] == true ||
          role == 'doctor' ||
          role == 'receptionist' ||
          role == 'admin';

      // Only count genuine patient/app users
      if (isStaff) continue;

      final phone = (data['phone'] as String? ?? '').trim();
      final uid = doc.id;
      final key = phone.isNotEmpty ? _normalizePhone(phone) : uid;

      if (key.isNotEmpty && seenKeys.contains(key)) continue;
      if (key.isNotEmpty) seenKeys.add(key);

      final date = _parseDate(data['createdAt']) ??
          _parseDate(data['registeredAt']) ??
          _parseDate(data['updatedAt']) ??
          _parseDate(data['lastLoginAt']) ??
          now;

      userDates.add(date);
    }

    // 2. Cross-reference patients collection for app-registered patients
    for (final patient in patientsList) {
      if (patient.source == PatientSource.app) {
        final key = _normalizePhone(patient.phone);
        if (key.isNotEmpty && seenKeys.contains(key)) continue;
        if (key.isNotEmpty) seenKeys.add(key);
        userDates.add(patient.createdAt);
      }
    }

    // 3. Compute counts
    int countToday = 0;
    int countWeek = 0;
    int countMonth = 0;
    int count6Months = 0;
    final int countTotal = userDates.length;

    for (final regDate in userDates) {
      // Daily (today)
      if (regDate.isAfter(startOfToday) ||
          (regDate.year == now.year &&
              regDate.month == now.month &&
              regDate.day == now.day)) {
        countToday++;
      }

      // Weekly (this week or last 7 days)
      if (regDate.isAfter(sevenDaysAgo) || regDate.isAfter(startOfWeek)) {
        countWeek++;
      }

      // Monthly (this month or last 30 days)
      if (regDate.isAfter(thirtyDaysAgo) ||
          regDate.isAfter(startOfMonth) ||
          (regDate.year == now.year && regDate.month == now.month)) {
        countMonth++;
      }

      // 6 Months
      if (regDate.isAfter(sixMonthsAgo)) {
        count6Months++;
      }
    }

    return AppRegistrationStats(
      today: countToday,
      thisWeek: countWeek,
      thisMonth: countMonth,
      past6Months: count6Months,
      total: countTotal,
    );
  }).handleError((error) {
    debugPrint('Error streaming app registration stats: $error');
    return AppRegistrationStats.empty;
  });
});
