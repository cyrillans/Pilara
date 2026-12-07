import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class AppPreferenceStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class _SecureAppPreferenceStore implements AppPreferenceStore {
  const _SecureAppPreferenceStore();

  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);
}

class AppPreferences extends ChangeNotifier {
  AppPreferences({AppPreferenceStore? store})
      : _store = store ?? const _SecureAppPreferenceStore();

  static final instance = AppPreferences();

  static const _themeKey = 'pilara_theme_mode';
  static const _languageKey = 'pilara_language';
  static const _notificationsKey = 'pilara_notifications_enabled';
  static const _appLockKey = 'pilara_app_lock_enabled';

  final AppPreferenceStore _store;
  final ValueNotifier<int> language = ValueNotifier(0);
  bool _isDarkMode = false;
  bool _notificationsEnabled = true;
  bool _appLockEnabled = false;

  bool get isDarkMode => _isDarkMode;
  bool get notificationsEnabled => _notificationsEnabled;
  bool get appLockEnabled => _appLockEnabled;
  ThemeMode get themeMode => _isDarkMode ? ThemeMode.dark : ThemeMode.light;
  Locale get locale =>
      language.value == 1 ? const Locale('en') : const Locale('id');

  Future<void> initialize() async {
    final savedTheme = await _store.read(_themeKey);
    final savedLanguage = await _store.read(_languageKey);
    final savedNotifications = await _store.read(_notificationsKey);
    final savedAppLock = await _store.read(_appLockKey);
    _isDarkMode = savedTheme == 'dark';
    _notificationsEnabled = savedNotifications != 'false';
    _appLockEnabled = savedAppLock == 'true';
    language.value = savedLanguage == 'en' ? 1 : 0;
  }

  Future<void> setAppLockEnabled(bool enabled) async {
    await _store.write(_appLockKey, enabled.toString());
    _appLockEnabled = enabled;
    notifyListeners();
  }

  Future<void> setDarkMode(bool enabled) async {
    await _store.write(_themeKey, enabled ? 'dark' : 'light');
    _isDarkMode = enabled;
    notifyListeners();
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    await _store.write(_notificationsKey, enabled.toString());
    _notificationsEnabled = enabled;
    notifyListeners();
  }

  Future<void> setLanguage(String languageCode) async {
    if (languageCode != 'id' && languageCode != 'en') {
      throw ArgumentError.value(languageCode, 'languageCode');
    }
    await _store.write(_languageKey, languageCode);
    language.value = languageCode == 'en' ? 1 : 0;
    notifyListeners();
  }
}

final ValueNotifier<int> appLanguage = AppPreferences.instance.language;
