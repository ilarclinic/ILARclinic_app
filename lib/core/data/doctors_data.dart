import '../models/doctor_model.dart';

/// Base repository of ILAR Clinic specialists.
/// Clinic locations, working days, and consultation timings are configured
/// dynamically by each doctor in Doctor Profile & Settings (stored in Firestore).
class DoctorsData {
  DoctorsData._();

  static const Doctor ramprasath = Doctor(
    id: 'ramprasath',
    name: 'Dr. D. R. Ramprasath',
    specialty: 'Orthopaedics',
    specialtySubtitle: 'Orthopaedics & Joint Replacement',
    initials: 'DR',
    credentials:
        'MS Ortho, D.Ortho · Professor of Orthopaedics, Stanley Medical College',
    shortBio:
        'Senior Orthopaedic Surgeon and Professor of Orthopaedics at Stanley Medical College with 20+ years of clinical excellence in trauma care, joint replacement, spine disorders, and sports injury management.',
    photoAsset: 'assets/docphoto/ramprasathpfp.jpeg',
    schedule: [],
  );

  static const Doctor anuradha = Doctor(
    id: 'anuradha',
    name: 'Dr. L. V. Anuradha',
    specialty: "Women's Health",
    specialtySubtitle: 'Obstetrics & Gynaecology, Infertility',
    initials: 'LA',
    credentials:
        'DGO, DNB (OG), DRM (UKSH, Germany) · Obstetrician & Gynaecologist',
    shortBio:
        'Reproductive Medicine and Women\'s Health specialist with advanced training from Germany. Dedicated to compassionate prenatal care, infertility management, and women\'s preventive wellness.',
    photoAsset: 'assets/docphoto/anuradhapfp.jpeg',
    schedule: [],
  );

  static const List<Doctor> all = [ramprasath, anuradha];

  static Doctor? findById(String id) {
    if (id == 'ramprasath') return ramprasath;
    if (id == 'anuradha') return anuradha;
    return null;
  }
}
