import 'package:flutter_test/flutter_test.dart';
import 'package:ilarclinic/core/models/record_model.dart';

void main() {
  group('Patient Medical Report Doctor Selection & Access Control Tests', () {
    test('MedicalReport converts to and from JSON preserving doctorId and doctorName', () {
      final report = MedicalReport(
        id: 'rep_123',
        name: 'Pelvic Ultrasound Scan',
        extension: 'pdf',
        uploadedAt: DateTime(2026, 11, 18, 10, 30),
        fileSizeBytes: 2048576,
        localPath: '/storage/rep_123.pdf',
        status: UploadStatus.success,
        patientId: '+919876543210',
        doctorId: 'anuradha',
        doctorName: 'Dr. Anuradha',
      );

      final json = report.toJson();
      expect(json['id'], 'rep_123');
      expect(json['doctorId'], 'anuradha');
      expect(json['doctorName'], 'Dr. Anuradha');
      expect(json['patientId'], '+919876543210');

      final reconstructed = MedicalReport.fromJson(json);
      expect(reconstructed.id, report.id);
      expect(reconstructed.name, report.name);
      expect(reconstructed.doctorId, 'anuradha');
      expect(reconstructed.doctorName, 'Dr. Anuradha');
    });

    test('Legacy reports without doctorId default to clinic-wide visibility (both doctors)', () {
      final legacyJson = {
        'id': 'legacy_rep_001',
        'name': 'Complete Blood Count',
        'extension': 'pdf',
        'uploadedAt': '2026-11-01T09:00:00.000',
        'fileSizeBytes': 102400,
        'localPath': '',
        'status': 'success',
        'patientId': '+919876543210',
        // doctorId and doctorName absent
      };

      final legacyReport = MedicalReport.fromJson(legacyJson);
      expect(legacyReport.doctorId, isNull);
      expect(legacyReport.doctorName, isNull);

      // Both doctors can see legacy reports
      expect(legacyReport.isVisibleToDoctor('anuradha'), isTrue);
      expect(legacyReport.isVisibleToDoctor('ramprasath'), isTrue);
    });

    test('Doctor-specific reports restrict visibility strictly to the assigned specialist', () {
      final gynaeReport = MedicalReport(
        id: 'rep_gynae_01',
        name: 'Follicular Study Report',
        extension: 'pdf',
        uploadedAt: DateTime.now(),
        fileSizeBytes: 500000,
        localPath: '',
        patientId: '+919876543210',
        doctorId: 'anuradha',
        doctorName: 'Dr. Anuradha',
      );

      final orthoReport = MedicalReport(
        id: 'rep_ortho_01',
        name: 'Right Knee AP Lateral X-Ray',
        extension: 'png',
        uploadedAt: DateTime.now(),
        fileSizeBytes: 1200000,
        localPath: '',
        patientId: '+919876543210',
        doctorId: 'ramprasath',
        doctorName: 'Dr. Ramprasath',
      );

      final generalReport = MedicalReport(
        id: 'rep_general_01',
        name: 'Fasting Blood Sugar & Lipid Profile',
        extension: 'pdf',
        uploadedAt: DateTime.now(),
        fileSizeBytes: 300000,
        localPath: '',
        patientId: '+919876543210',
        doctorId: 'both',
        doctorName: 'Both Doctors',
      );

      // Dr. Anuradha's view
      expect(gynaeReport.isVisibleToDoctor('anuradha'), isTrue);
      expect(orthoReport.isVisibleToDoctor('anuradha'), isFalse);
      expect(generalReport.isVisibleToDoctor('anuradha'), isTrue);

      // Dr. Ramprasath's view
      expect(gynaeReport.isVisibleToDoctor('ramprasath'), isFalse);
      expect(orthoReport.isVisibleToDoctor('ramprasath'), isTrue);
      expect(generalReport.isVisibleToDoctor('ramprasath'), isTrue);
    });

    test('Reports filtering simulation matches patient details tab logic', () {
      final reports = [
        MedicalReport(
          id: '1',
          name: 'Gynae Ultrasound',
          extension: 'pdf',
          uploadedAt: DateTime.now(),
          fileSizeBytes: 1000,
          localPath: '',
          doctorId: 'anuradha',
        ),
        MedicalReport(
          id: '2',
          name: 'Lumbar Spine MRI',
          extension: 'pdf',
          uploadedAt: DateTime.now(),
          fileSizeBytes: 1000,
          localPath: '',
          doctorId: 'ramprasath',
        ),
        MedicalReport(
          id: '3',
          name: 'Routine Urine Routine',
          extension: 'pdf',
          uploadedAt: DateTime.now(),
          fileSizeBytes: 1000,
          localPath: '',
          doctorId: 'both',
        ),
      ];

      final anuradhaList = reports.where((r) => r.isVisibleToDoctor('anuradha')).toList();
      final ramprasathList = reports.where((r) => r.isVisibleToDoctor('ramprasath')).toList();

      expect(anuradhaList.map((r) => r.id).toList(), ['1', '3']);
      expect(ramprasathList.map((r) => r.id).toList(), ['2', '3']);
    });
  });
}
