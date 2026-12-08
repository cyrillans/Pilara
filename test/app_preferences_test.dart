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

  test('notification preference persists and defaults to enabled', () async {
    final store = _MemoryPreferenceStore();
    final preferences = AppPreferences(store: store);

    expect(preferences.notificationsEnabled, isTrue);
    await preferences.setNotificationsEnabled(false);

    final restored = AppPreferences(store: store);
    await restored.initialize();

    expect(restored.notificationsEnabled, isFalse);
    await restored.setNotificationsEnabled(true);

    final reenabled = AppPreferences(store: store);
    await reenabled.initialize();
    expect(reenabled.notificationsEnabled, isTrue);
  });

  test('dismissed agenda reminders persist across preference instances',
      () async {
    final store = _MemoryPreferenceStore();
    final preferences = AppPreferences(store: store);

    await preferences.dismissAgendaReminder('agenda-item-1');
    final restored = AppPreferences(store: store);

    expect(
      await restored.dismissedAgendaReminderIds(),
      contains('agenda-item-1'),
    );
    await restored.dismissAgendaReminder('agenda-item-1');
    expect((await restored.dismissedAgendaReminderIds()).length, 1);
  });

  test('app lock preference defaults to disabled and persists', () async {
    final store = _MemoryPreferenceStore();
    final preferences = AppPreferences(store: store);

    expect(preferences.appLockEnabled, isFalse);
    await preferences.setAppLockEnabled(true);

    final restored = AppPreferences(store: store);
    await restored.initialize();

    expect(restored.appLockEnabled, isTrue);
    await restored.setAppLockEnabled(false);

    final disabled = AppPreferences(store: store);
    await disabled.initialize();
    expect(disabled.appLockEnabled, isFalse);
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
