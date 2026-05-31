import 'package:flutter/material.dart';
import '../services/preferences_service.dart';

/// Manages the app theme (light/dark) with persistence via SharedPreferences.
class ThemeProvider extends ChangeNotifier {
  final PreferencesService _prefs = PreferencesService();

  bool _isDarkMode = false;

  bool get isDarkMode => _isDarkMode;
  ThemeMode get themeMode => _isDarkMode ? ThemeMode.dark : ThemeMode.light;

  ThemeProvider() {
    _loadTheme();
  }

  /// Loads the saved theme preference on startup
  Future<void> _loadTheme() async {
    _isDarkMode = await _prefs.getDarkMode();
    notifyListeners();
  }

  /// Toggles between light and dark mode and persists the choice
  Future<void> toggleTheme(bool value) async {
    _isDarkMode = value;
    await _prefs.setDarkMode(value);
    notifyListeners();
  }
}
