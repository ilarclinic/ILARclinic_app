import '../../../core/models/record_model.dart';
import '../../../receptionist/data/models/patient_rx.dart';
import '../../../receptionist/data/models/visit_rx.dart';
import '../models/prescription_rx.dart';

/// Legacy mock data placeholder — completely cleared so no mock patient data appears.
class MockPatientsData {
  static final String todayYMD = DateTime.now().toIso8601String().split('T')[0];

  static List<PatientRx> get allMockPatients => const [];
  static List<VisitRx> get allMockVisits => const [];
  static List<PrescriptionRx> get allMockPrescriptions => const [];
  static List<MedicalReport> get allMockReports => const [];
}
