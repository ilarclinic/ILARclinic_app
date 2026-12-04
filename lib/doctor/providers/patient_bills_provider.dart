import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../receptionist/data/models/bill_rx.dart';
import '../../receptionist/providers/receptionist_providers.dart';

/// Provides bills specifically for a given patientId (or matching phone number).
final patientBillsProvider = Provider.family<List<BillRx>, String>((ref, patientId) {
  final bills = ref.watch(billsStreamProvider).valueOrNull ?? [];
  final patients = ref.watch(patientsStreamProvider).valueOrNull ?? [];

  // 1. Identify matched patient from registry if patientId is an internal ID or phone
  final isPrefixedId = patientId.startsWith('PAT-') || patientId.startsWith('doc_pat_');
  final cleanInput = isPrefixedId ? '' : patientId.replaceAll(RegExp(r'[^0-9]'), '');
  final last10Input = cleanInput.length >= 10
      ? cleanInput.substring(cleanInput.length - 10)
      : (cleanInput.length >= 7 ? cleanInput : '');

  final matchedPatient = patients.where((p) {
    if (p.id == patientId) return true;
    if (last10Input.isNotEmpty) {
      final pPhone = p.phone.replaceAll(RegExp(r'[^0-9]'), '');
      if (pPhone.contains(last10Input)) return true;
    }
    return false;
  }).firstOrNull;

  final phonesToMatch = <String>{};
  if (last10Input.isNotEmpty) phonesToMatch.add(last10Input);
  if (matchedPatient != null && matchedPatient.phone.isNotEmpty) {
    final digits = matchedPatient.phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length >= 10) {
      phonesToMatch.add(digits.substring(digits.length - 10));
    } else if (digits.isNotEmpty) {
      phonesToMatch.add(digits);
    }
  }

  final idsToMatch = <String>{patientId};
  if (matchedPatient != null) {
    idsToMatch.add(matchedPatient.id);
  }

  final filtered = bills.where((b) {
    // A. Direct ID match
    if (idsToMatch.contains(b.patientId)) return true;

    // B. Phone match (check both b.patientPhone and b.patientId in case patientId is phone)
    final bPhoneDigits = b.patientPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final bPhone10 = bPhoneDigits.length >= 10
        ? bPhoneDigits.substring(bPhoneDigits.length - 10)
        : bPhoneDigits;

    final bPidDigits = b.patientId.replaceAll(RegExp(r'[^0-9]'), '');
    final bPid10 = bPidDigits.length >= 10
        ? bPidDigits.substring(bPidDigits.length - 10)
        : bPidDigits;

    for (final phone in phonesToMatch) {
      if (phone.isEmpty) continue;
      if (bPhone10.isNotEmpty && (bPhone10 == phone || bPhoneDigits.contains(phone))) {
        return true;
      }
      if (bPid10.isNotEmpty && (bPid10 == phone || bPidDigits.contains(phone))) {
        return true;
      }
    }

    // C. Name match fallback (if matchedPatient found)
    if (matchedPatient != null &&
        matchedPatient.name.trim().isNotEmpty &&
        b.patientName.trim().isNotEmpty) {
      if (b.patientName.trim().toLowerCase() == matchedPatient.name.trim().toLowerCase()) {
        return true;
      }
    }

    return false;
  }).toList();

  filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return filtered;
});

/// Provides all bills awaiting doctor review (from receptionist)
final pendingBillReviewsProvider = Provider<List<BillRx>>((ref) {
  final bills = ref.watch(billsStreamProvider).valueOrNull ?? [];
  final pending = bills.where((b) => b.reviewStatus == 'pending_review').toList();
  pending.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return pending;
});

/// Badge count for pending bill reviews
final pendingBillReviewCountProvider = Provider<int>((ref) {
  final pending = ref.watch(pendingBillReviewsProvider);
  return pending.length;
});
