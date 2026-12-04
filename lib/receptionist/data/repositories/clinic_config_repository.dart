import 'dart:async';
import '../models/clinic_config_rx.dart';

abstract class ClinicConfigRepository {
  Stream<ClinicConfig> streamConfig();
  Future<ClinicConfig> getConfig();
  Future<void> updateConfig(ClinicConfig config);
  Future<void> clear();
}

// TODO: remove when backend connects
class InMemoryClinicConfigRepository implements ClinicConfigRepository {
  ClinicConfig _config = const ClinicConfig(
    clinicInfo: ClinicInfo(
      name: 'ILAR Clinic',
      address: '106, BB Rd, opp. Aavin Parlour, Perambur, Chennai 600011',
      phone: '+91 95660 24185',
      email: 'ilarclinic@gmail.com',
      logoAsset: 'assets/logo/ilar_clinic_logo_png_192x192.png',
    ),
    doctors: [
      DoctorConfig(
        id: 'ramprasath',
        name: 'Dr. D. R. Ramprasath',
        specialty: 'Orthopaedics',
        specialtySubtitle: 'Orthopaedics & Joint Replacement',
        isActive: true,
        photoAsset: 'assets/docphoto/ramprasathpfp.jpeg',
      ),
      DoctorConfig(
        id: 'anuradha',
        name: 'Dr. L. V. Anuradha',
        specialty: 'Obstetrics & Gynaecology',
        specialtySubtitle: 'Obstetrics & High-Risk Pregnancy Care',
        isActive: true,
        photoAsset: 'assets/docphoto/anuradhapfp.jpeg',
      ),
    ],
  );

  final _controller = StreamController<ClinicConfig>.broadcast();

  InMemoryClinicConfigRepository() {
    _emit();
  }

  void _emit() {
    _controller.add(_config);
  }

  @override
  Stream<ClinicConfig> streamConfig() async* {
    yield _config;
    yield* _controller.stream;
  }

  @override
  Future<ClinicConfig> getConfig() async => _config;

  @override
  Future<void> updateConfig(ClinicConfig config) async {
    _config = config;
    _emit();
  }

  @override
  Future<void> clear() async {
    _config = const ClinicConfig();
    _emit();
  }

  void dispose() {
    _controller.close();
  }
}

