import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/services/app_preferences.dart';

class _MemoryPreferenceStore implements AppPreferenceStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  test('theme and language preferences persist and restore', () async {
    final store = _MemoryPreferenceStore();
    final preferences = AppPreferences(store: store);

    await preferences.setDarkMode(true);
    await preferences.setLanguage('en');

    final restored = AppPreferences(store: store);
    await restored.initialize();

    expect(restored.themeMode, ThemeMode.dark);
    expect(restored.locale, const Locale('en'));
    expect(restored.language.value, 1);
  });

  test('unsupported language is rejected without changing the saved value',
      () async {
    final store = _MemoryPreferenceStore();
    final preferences = AppPreferences(store: store);

    await expectLater(
      preferences.setLanguage('fr'),
      throwsArgumentError,
    );

    expect(store.values, isEmpty);
    expect(preferences.locale, const Locale('id'));
  });
}
