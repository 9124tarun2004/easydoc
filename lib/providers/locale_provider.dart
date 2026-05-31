import 'package:flutter/material.dart';
import '../services/preferences_service.dart';

/// Manages the app locale (language) with persistence via SharedPreferences.
class LocaleProvider extends ChangeNotifier {
  final PreferencesService _prefs = PreferencesService();

  Locale _locale = const Locale('en');

  Locale get locale => _locale;

  /// Maps display language names to BCP-47 locale codes
  static const Map<String, String> languageToCode = {
    'English': 'en',
    'Spanish': 'es',
    'French': 'fr',
    'German': 'de',
    'Arabic': 'ar',
    'Hindi': 'hi',
  };

  static const Map<String, String> codeToLanguage = {
    'en': 'English',
    'es': 'Spanish',
    'fr': 'French',
    'de': 'German',
    'ar': 'Arabic',
    'hi': 'Hindi',
  };

  LocaleProvider() {
    _loadLocale();
  }

  String get currentLanguageName =>
      codeToLanguage[_locale.languageCode] ?? 'English';

  Future<void> _loadLocale() async {
    final lang = await _prefs.getLanguage();
    final code = languageToCode[lang] ?? 'en';
    _locale = Locale(code);
    notifyListeners();
  }

  /// Changes the app locale and persists the choice
  Future<void> setLanguage(String languageName) async {
    final code = languageToCode[languageName] ?? 'en';
    _locale = Locale(code);
    await _prefs.setLanguage(languageName);
    notifyListeners();
  }
}
