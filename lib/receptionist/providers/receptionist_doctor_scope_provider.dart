import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ui/billing/billing_controller.dart';
import '../ui/new_patient/new_patient_controller.dart';
import '../ui/queue/queue_controller.dart';
import '../ui/surgeries/surgeries_controller.dart';
import 'receptionist_providers.dart';

class ReceptionistDoctorScope {
  final String? doctorId; // null = All Doctors
  final String? doctorName;
  final bool hasChosenOnLogin;

  const ReceptionistDoctorScope({
    this.doctorId,
    this.doctorName,
    this.hasChosenOnLogin = false,
  });

  String get displayLabel {
    if (doctorId == null || doctorName == null || doctorName!.trim().isEmpty) {
      return 'All Doctors';
    }
    final name = doctorName!.trim();
    return name.toLowerCase().startsWith('dr.') ? name : 'Dr. $name';
  }

  ReceptionistDoctorScope copyWith({
    String? doctorId,
    bool clearDoctor = false,
    String? doctorName,
    bool? hasChosenOnLogin,
  }) {
    return ReceptionistDoctorScope(
      doctorId: clearDoctor ? null : (doctorId ?? this.doctorId),
      doctorName: clearDoctor ? null : (doctorName ?? this.doctorName),
      hasChosenOnLogin: hasChosenOnLogin ?? this.hasChosenOnLogin,
    );
  }
}

class ReceptionistDoctorScopeNotifier
    extends StateNotifier<ReceptionistDoctorScope> {
  final Ref _ref;

  ReceptionistDoctorScopeNotifier(this._ref)
      : super(const ReceptionistDoctorScope());

  static String? normalizeDoctorNameForFilter(String? rawName) {
    if (rawName == null) return null;
    var clean = rawName.trim();
    if (clean.isEmpty) return null;
    if (clean.toLowerCase().startsWith('dr. ')) {
      clean = clean.substring(4).trim();
    } else if (clean.toLowerCase().startsWith('dr.')) {
      clean = clean.substring(3).trim();
    }
    return clean.isEmpty ? null : clean;
  }

  /// Selects an active doctor (or `null` for All Doctors) and synchronizes
  /// Queue, Billing, Surgeries, and New Patient controllers immediately.
  Future<void> selectDoctor({
    String? doctorId,
    String? doctorName,
    bool persistToStaffSettings = true,
  }) async {
    final isAll = doctorId == null || doctorId.trim().isEmpty;
    state = ReceptionistDoctorScope(
      doctorId: isAll ? null : doctorId,
      doctorName: isAll ? null : doctorName,
      hasChosenOnLogin: true,
    );

    _ref
        .read(queueControllerProvider.notifier)
        .setDoctor(isAll ? null : doctorId);
    _ref
        .read(surgeriesControllerProvider.notifier)
        .setDoctor(isAll ? null : doctorId);
    _ref
        .read(billingControllerProvider.notifier)
        .setDoctorFilter(isAll ? null : normalizeDoctorNameForFilter(doctorName));

    if (!isAll) {
      _ref.read(newPatientControllerProvider.notifier).setDoctor(doctorId);
    }

    if (persistToStaffSettings) {
      try {
        final staff = await _ref.read(staffRepositoryProvider).getCurrentStaff();
        await _ref.read(staffRepositoryProvider).updateSettings(
              staff.settings.copyWith(defaultDoctorId: isAll ? null : doctorId),
            );
      } catch (_) {}
    }
  }

  void reset() {
    state = const ReceptionistDoctorScope();
  }
}

final receptionistDoctorScopeProvider = StateNotifierProvider<
    ReceptionistDoctorScopeNotifier, ReceptionistDoctorScope>((ref) {
  return ReceptionistDoctorScopeNotifier(ref);
});
