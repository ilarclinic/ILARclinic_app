// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'package:flutter/foundation.dart';
import 'doorbell_audio_data.dart';

html.AudioElement? _activeAudio;

Future<void> playDoorbellChimeImpl() async {
  try {
    stopDoorbellChimeImpl();
    final audio = html.AudioElement('data:audio/mp3;base64,$kDoorbellChimeBase64');
    audio.autoplay = true;
    _activeAudio = audio;
    await audio.play();
  } catch (e) {
    debugPrint('Web Audio playback fallback: $e');
    try {
      final fallback = html.AudioElement('assets/assets/dragon-studio-doorbell-chime-sfx-free-482878.mp3');
      fallback.autoplay = true;
      _activeAudio = fallback;
      await fallback.play();
    } catch (_) {
      try {
        final fallback2 = html.AudioElement('assets/dragon-studio-doorbell-chime-sfx-free-482878.mp3');
        fallback2.autoplay = true;
        _activeAudio = fallback2;
        await fallback2.play();
      } catch (_) {}
    }
  }
}

Future<void> stopDoorbellChimeImpl() async {
  try {
    if (_activeAudio != null) {
      _activeAudio!.pause();
      _activeAudio!.currentTime = 0;
      _activeAudio = null;
    }
  } catch (e) {
    debugPrint('Stop Web Audio notice: $e');
  }
}

Future<void> playNotificationSoundImpl() async {
  // Web sound alert
}

