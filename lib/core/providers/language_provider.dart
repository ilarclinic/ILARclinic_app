import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  static LanguageOption _persistedOption = supportedLanguages.first;

  LanguageNotifier() : super(_persistedOption);

  void setLanguageByCode(String code) {
    final lower = code.toLowerCase().trim();
    final match = supportedLanguages.where((l) =>
        l.code.toLowerCase() == lower ||
        l.name.toLowerCase() == lower).firstOrNull;
    if (match != null) {
      _persistedOption = match;
      state = match;
    }
  }

  void setLanguage(LanguageOption option) {
    _persistedOption = option;
    state = option;
  }
}

final languageProvider =
    StateNotifierProvider<LanguageNotifier, LanguageOption>((ref) {
  return LanguageNotifier();
});
