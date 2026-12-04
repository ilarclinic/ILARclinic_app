import '../../doctor/data/models/prescription_rx.dart';

/// Upload status for medical reports.
enum UploadStatus { uploading, success, failed }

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

/// Represents an uploaded medical report or lab result.
class MedicalReport {
  final String id;
  final String name;
  final String extension;
  final DateTime uploadedAt;
  final int fileSizeBytes;
  final String localPath;
  final UploadStatus status;
  final double? uploadProgress;
  final String? patientId;
  final String? storageUrl;
  final String? doctorId; // 'anuradha', 'ramprasath', or 'both'
  final String? doctorName; // e.g. 'Dr. Anuradha', 'Dr. Ramprasath', 'Both Doctors'
  final String uploadedByRole; // 'patient', 'doctor', 'receptionist'
  final String uploadedByName; // e.g. 'Adil (Patient)', 'Dr. Ramprasath', 'Dr. Anuradha', 'Reception'
  final String? uploadedById; // Phone or staff ID

  const MedicalReport({
    required this.id,
    required this.name,
    required this.extension,
    required this.uploadedAt,
    required this.fileSizeBytes,
    required this.localPath,
    this.status = UploadStatus.success,
    this.uploadProgress,
    this.patientId,
    this.storageUrl,
    this.doctorId,
    this.doctorName,
    this.uploadedByRole = 'patient',
    this.uploadedByName = 'Patient',
    this.uploadedById,
  });

  String get formattedSize {
    if (fileSizeBytes < 1024) return '$fileSizeBytes B';
    if (fileSizeBytes < 1024 * 1024) {
      return '${(fileSizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Whether this report is visible to a specific doctor by ID.
  /// Reports with no doctorId, empty doctorId, 'both', or 'all' are visible to all doctors.
  bool isVisibleToDoctor(String? docId) {
    if (doctorId == null ||
        doctorId!.isEmpty ||
        doctorId == 'both' ||
        doctorId == 'all') {
      return true;
    }
    if (docId == null || docId.isEmpty) return true;
    return doctorId!.toLowerCase() == docId.toLowerCase();
  }

  /// Whether the given role can delete this report.
  /// Doctors and Admins can delete at any time.
  /// Patients can only delete if uploaded within the last 5 minutes (300 seconds).
  bool canDeleteBy(String role, {DateTime? now}) {
    if (role == 'doctor' || role == 'admin') return true;
    if (role == 'patient') {
      final current = now ?? DateTime.now();
      final difference = current.difference(uploadedAt);
      return difference.inSeconds <= 300 && difference.inSeconds >= -30;
    }
    return false;
  }

  /// Remaining seconds in the 5-minute deletion window (for patients).
  /// Returns 0 if expired.
  int remainingDeleteSeconds({DateTime? now}) {
    final current = now ?? DateTime.now();
    final elapsed = current.difference(uploadedAt).inSeconds;
    final remaining = 300 - elapsed;
    return remaining > 0 ? remaining : 0;
  }

  MedicalReport copyWith({
    String? id,
    String? name,
    String? extension,
    DateTime? uploadedAt,
    int? fileSizeBytes,
    String? localPath,
    UploadStatus? status,
    double? uploadProgress,
    String? patientId,
    String? storageUrl,
    String? doctorId,
    String? doctorName,
    String? uploadedByRole,
    String? uploadedByName,
    String? uploadedById,
  }) {
    return MedicalReport(
      id: id ?? this.id,
      name: name ?? this.name,
      extension: extension ?? this.extension,
      uploadedAt: uploadedAt ?? this.uploadedAt,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      localPath: localPath ?? this.localPath,
      status: status ?? this.status,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      patientId: patientId ?? this.patientId,
      storageUrl: storageUrl ?? this.storageUrl,
      doctorId: doctorId ?? this.doctorId,
      doctorName: doctorName ?? this.doctorName,
      uploadedByRole: uploadedByRole ?? this.uploadedByRole,
      uploadedByName: uploadedByName ?? this.uploadedByName,
      uploadedById: uploadedById ?? this.uploadedById,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'extension': extension,
        'uploadedAt': uploadedAt.toIso8601String(),
        'fileSizeBytes': fileSizeBytes,
        'localPath': localPath,
        'status': status.name,
        'uploadProgress': uploadProgress,
        'patientId': patientId,
        'storageUrl': storageUrl,
        'doctorId': doctorId,
        'doctorName': doctorName,
        'uploadedByRole': uploadedByRole,
        'uploadedByName': uploadedByName,
        'uploadedById': uploadedById,
      };

  factory MedicalReport.fromJson(Map<String, dynamic> json) => MedicalReport(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        extension: json['extension'] as String? ?? 'pdf',
        uploadedAt: json['uploadedAt'] != null
            ? DateTime.tryParse(json['uploadedAt'] as String) ?? DateTime.now()
            : DateTime.now(),
        fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt() ?? 0,
        localPath: json['localPath'] as String? ?? '',
        status: UploadStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => UploadStatus.success,
        ),
        uploadProgress: (json['uploadProgress'] as num?)?.toDouble(),
        patientId: json['patientId'] as String?,
        storageUrl: json['storageUrl'] as String?,
        doctorId: json['doctorId'] as String?,
        doctorName: json['doctorName'] as String?,
        uploadedByRole: json['uploadedByRole'] as String? ?? 'patient',
        uploadedByName: json['uploadedByName'] as String? ?? 'Patient',
        uploadedById: json['uploadedById'] as String?,
      );
}
