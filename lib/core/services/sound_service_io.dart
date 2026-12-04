import 'dart:io';
import 'package:flutter/foundation.dart';
import 'doorbell_audio_data.dart';

File? _tempAudioFile;
Process? _currentProcess;

Future<void> playDoorbellChimeImpl() async {
  try {
    stopDoorbellChimeImpl();
    if (Platform.isWindows) {
      if (_tempAudioFile == null || !await _tempAudioFile!.exists()) {
        final tempDir = Directory.systemTemp;
        _tempAudioFile = File('${tempDir.path}\\ilar_doorbell_chime.mp3');
        await _tempAudioFile!.writeAsBytes(doorbellAudioBytes, flush: true);
      }
      final path = _tempAudioFile!.path.replaceAll("'", "''");
      _currentProcess = await Process.start('powershell', [
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        "Add-Type -AssemblyName presentationCore; \$p = New-Object System.Windows.Media.MediaPlayer; \$p.Open([Uri]'$path'); \$p.Play(); Start-Sleep -Milliseconds 2500"
      ]);
    }
  } catch (e) {
    debugPrint('IO Sound playback error: $e');
  }
}

Future<void> stopDoorbellChimeImpl() async {
  try {
    _currentProcess?.kill();
    _currentProcess = null;
  } catch (e) {
    debugPrint('Stop IO Sound notice: $e');
  }
}

Future<void> playNotificationSoundImpl() async {
  try {
    if (Platform.isWindows) {
      await Process.start('powershell', [
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        "[System.Media.SystemSounds]::Asterisk.Play()"
      ]);
    }
  } catch (e) {
    debugPrint('IO notification sound error: $e');
  }
}

