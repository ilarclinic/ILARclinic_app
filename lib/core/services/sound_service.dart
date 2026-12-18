import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'sound_service_stub.dart'
    if (dart.library.html) 'sound_service_web.dart'
    if (dart.library.io) 'sound_service_io.dart';

abstract class SoundService {
  static AudioPlayer? _doorbellPlayer;

  /// Plays the clinic doorbell chime SFX (`assets/dragon-studio-doorbell-chime-sfx-free-482878.mp3`)
  /// across Android, iOS, Windows, macOS, and Web when the doctor calls the reception desk.
  static Future<void> playDoorbellChime() async {
    try {
      await stopDoorbellChime();
      final player = _doorbellPlayer ??= AudioPlayer();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(1.0);
      await player.play(
        AssetSource('dragon-studio-doorbell-chime-sfx-free-482878.mp3'),
      );
      return;
    } catch (e) {
      debugPrint('AudioPlayer doorbell fallback: $e');
    }
    await playDoorbellChimeImpl();
  }

  /// Stops any currently playing doorbell chime SFX immediately.
  static Future<void> stopDoorbellChime() async {
    try {
      await _doorbellPlayer?.stop();
    } catch (e) {
      debugPrint('AudioPlayer stop notice: $e');
    }
    await stopDoorbellChimeImpl();
  }

  /// Plays a standard notification alert tone for new appointments, cancellations, etc.
  static Future<void> playNotificationSound() => playNotificationSoundImpl();
}

