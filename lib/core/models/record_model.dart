import '../../doctor/data/models/prescription_rx.dart';

/// Represents a digital prescription issued to a patient.
class Prescription {
  final String id;
  final String doctorName;
  final String specialty;
  final DateTime issuedAt;
  final String diagnosis;
  final int medicineCount;
  final String pdfPath;
  final String? doctorPhotoAsset;
  final String? doctorInitials;
  final String? bookingRef;
  final String? patientName;
  final int? patientAge;
  final String? patientGender;
  final PrescriptionRx? rawRx;

  const Prescription({
    required this.id,
    required this.doctorName,
    required this.specialty,
    required this.issuedAt,
    required this.diagnosis,
    required this.medicineCount,
    required this.pdfPath,
    this.doctorPhotoAsset,
    this.doctorInitials,
    this.bookingRef,
    this.patientName,
    this.patientAge,
    this.patientGender,
    this.rawRx,
  });
}
