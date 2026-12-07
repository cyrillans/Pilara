import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/services/app_lock_authenticator.dart';
import 'package:pilara/services/app_preferences.dart';
import 'package:pilara/widgets/app_lock_gate.dart';

class _MemoryPreferenceStore implements AppPreferenceStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

class _FakeAuthenticator implements AppLockAuthenticator {
  bool result = false;

  @override
  Future<bool> authenticate({required String localizedReason}) async => result;

  @override
  Future<bool> isDeviceSupported() async => true;
}

void main() {
  testWidgets('locked app stays covered until device auth succeeds',
      (tester) async {
    final preferences = AppPreferences(store: _MemoryPreferenceStore());
    await preferences.setAppLockEnabled(true);
    final authenticator = _FakeAuthenticator();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        home: AppLockGate(
          preferences: preferences,
          authenticator: authenticator,
          child: const Text('Protected content'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pilara is locked'), findsOneWidget);
    expect(find.text('Protected content'), findsNothing);

    authenticator.result = true;
    await tester.tap(find.text('Unlock Pilara'));
    await tester.pumpAndSettle();

    expect(find.text('Pilara is locked'), findsNothing);
    expect(find.text('Protected content'), findsOneWidget);
  });
}
