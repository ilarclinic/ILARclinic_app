import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LanguageOption {
  final String code;
  final String name;
  final String nativeName;

  const LanguageOption({
    required this.code,
    required this.name,
    required this.nativeName,
  });

  String get displayName => '$name ($nativeName)';
}

const List<LanguageOption> supportedLanguages = [
  LanguageOption(code: 'en', name: 'English', nativeName: 'English'),
  LanguageOption(code: 'ta', name: 'Tamil', nativeName: 'தமிழ்'),
  LanguageOption(code: 'hi', name: 'Hindi', nativeName: 'हिन्दी'),
  LanguageOption(code: 'te', name: 'Telugu', nativeName: 'తెలుగు'),
  LanguageOption(code: 'ml', name: 'Malayalam', nativeName: 'മലയാളம்'),
  LanguageOption(code: 'kn', name: 'Kannada', nativeName: 'ಕನ್ನಡ'),
];

class LanguageNotifier extends StateNotifier<LanguageOption> {
  static const String _storageKey = 'ilar_preferred_language_v1';
  static LanguageOption _persistedOption = supportedLanguages.first;

  LanguageNotifier([LanguageOption? initial])
      : super(initial ?? _persistedOption);

  static LanguageOption? findOption(String codeOrName) {
    final lower = codeOrName.toLowerCase().trim();
    return supportedLanguages
        .where(
          (l) =>
              l.code.toLowerCase() == lower || l.name.toLowerCase() == lower,
        )
        .firstOrNull;
  }

  static Future<LanguageOption> loadSavedLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedCode = prefs.getString(_storageKey);
      if (savedCode != null) {
        final match = findOption(savedCode);
        if (match != null) {
          _persistedOption = match;
          return match;
        }
      }
    } catch (e) {
      debugPrint('LanguageNotifier.loadSavedLanguage notice: $e');
    }
    return supportedLanguages.first;
  }

  static Future<void> _saveCode(String code) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, code);
    } catch (e) {
      debugPrint('LanguageNotifier._saveCode notice: $e');
    }
  }

  void setLanguageByCode(String code) {
    final match = findOption(code);
    if (match != null) {
      _persistedOption = match;
      state = match;
      unawaited(_saveCode(match.code));
    }
  }

  void setLanguage(LanguageOption option) {
    _persistedOption = option;
    state = option;
    unawaited(_saveCode(option.code));
  }
}

final initialLanguageProvider = Provider<LanguageOption?>((ref) => null);

final languageProvider =
    StateNotifierProvider<LanguageNotifier, LanguageOption>((ref) {
  final initial = ref.watch(initialLanguageProvider);
  return LanguageNotifier(initial);
});
