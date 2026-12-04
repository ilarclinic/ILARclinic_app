import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/doctor_profile_rx.dart';

class DoctorSessionNotifier extends StateNotifier<DoctorProfileRx> {
  DoctorSessionNotifier() : super(DoctorProfileRx.defaultDoctors.first);

  void switchDoctor(String doctorId) {
    final matched = DoctorProfileRx.defaultDoctors.firstWhere(
      (d) => d.id == doctorId,
      orElse: () => DoctorProfileRx.defaultDoctors.first,
    );
    state = matched;
  }

  void toggleDoctor() {
    if (state.id == 'ramprasath') {
      switchDoctor('anuradha');
    } else {
      switchDoctor('ramprasath');
    }
  }

  void updateConsultationFee(double newFee) {
    state = state.copyWith(defaultConsultationFee: newFee);
  }
}

final doctorSessionProvider =
    StateNotifierProvider<DoctorSessionNotifier, DoctorProfileRx>((ref) {
  return DoctorSessionNotifier();
});

