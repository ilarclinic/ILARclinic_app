import 'sound_service_stub.dart'
    if (dart.library.html) 'sound_service_web.dart'
    if (dart.library.io) 'sound_service_io.dart';

abstract class SoundService {
  /// Plays the clinic doorbell chime SFX when the doctor calls the reception desk
  static Future<void> playDoorbellChime() => playDoorbellChimeImpl();

  /// Stops any currently playing doorbell chime SFX immediately
  static Future<void> stopDoorbellChime() => stopDoorbellChimeImpl();

  /// Plays a standard notification alert tone for new appointments, cancellations, etc.
  static Future<void> playNotificationSound() => playNotificationSoundImpl();
}

