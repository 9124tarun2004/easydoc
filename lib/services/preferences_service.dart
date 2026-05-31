import 'package:shared_preferences/shared_preferences.dart';

/// Service for managing local persistent settings using SharedPreferences.
/// Stores theme mode, onboarding status, and notification preferences.
class PreferencesService {
  // ─── Keys ─────────────────────────────────────────────────────────────────
  static const String _keyDarkMode = 'dark_mode';
  static const String _keyOnboardingDone = 'onboarding_done';
  static const String _keyNotifications = 'notifications_enabled';
  static const String _keyLanguage = 'selected_language';

  // ─── Dark Mode ────────────────────────────────────────────────────────────

  /// Returns true if dark mode is enabled (default: false)
  Future<bool> getDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyDarkMode) ?? false;
  }

  /// Saves the dark mode preference
  Future<void> setDarkMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyDarkMode, value);
  }

  // ─── Onboarding ───────────────────────────────────────────────────────────

  /// Returns true if the user has already seen the onboarding screens
  Future<bool> isOnboardingDone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyOnboardingDone) ?? false;
  }

  /// Marks onboarding as completed
  Future<void> setOnboardingDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyOnboardingDone, true);
  }

  // ─── Notifications ────────────────────────────────────────────────────────

  /// Returns true if notifications are enabled (default: true)
  Future<bool> getNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyNotifications) ?? true;
  }

  /// Saves the notifications preference
  Future<void> setNotifications(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyNotifications, value);
  }

  // ─── Language ─────────────────────────────────────────────────────────────

  /// Returns the selected language (default: 'English')
  Future<String> getLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyLanguage) ?? 'English';
  }

  /// Saves the selected language
  Future<void> setLanguage(String language) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLanguage, language);
  }

  // ─── Edit Draft ───────────────────────────────────────────────────────────

  /// Saves an unsaved edit draft for a document (auto-save).
  Future<void> saveEditDraft(String documentId, String content) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('draft_$documentId', content);
    await prefs.setString(
        'draft_time_$documentId', DateTime.now().toIso8601String());
  }

  /// Returns the saved draft content for a document, or null if none.
  Future<String?> getEditDraft(String documentId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('draft_$documentId');
  }

  /// Clears the saved draft for a document after successful save.
  Future<void> clearEditDraft(String documentId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('draft_$documentId');
    await prefs.remove('draft_time_$documentId');
  }

  // ─── Clear All ────────────────────────────────────────────────────────────

  /// Clears all stored preferences (used on logout)
  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    // Keep onboarding status — user shouldn't see it again after reinstall
    final onboardingDone = prefs.getBool(_keyOnboardingDone) ?? false;
    await prefs.clear();
    await prefs.setBool(_keyOnboardingDone, onboardingDone);
  }
}
