import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilara/screens/privacy_security_screen.dart';
import 'package:pilara/services/app_lock_authenticator.dart';
import 'package:pilara/services/app_preferences.dart';
import 'package:pilara/services/device_permission_service.dart';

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
  int authenticationCount = 0;
  bool supported = true;
  bool authenticated = true;

  @override
  Future<bool> authenticate({required String localizedReason}) async {
    authenticationCount++;
    return authenticated;
  }

  @override
  Future<bool> isDeviceSupported() async => supported;
}

class _FakePermissionService implements DevicePermissionService {
  bool settingsOpened = false;

  @override
  Future<Map<DevicePermission, bool>> checkStatuses() async => {
        DevicePermission.camera: true,
        DevicePermission.location: false,
        DevicePermission.notifications: true,
      };

  @override
  Future<bool> openSettings() async {
    settingsOpened = true;
    return true;
  }
}

void main() {
  testWidgets('app lock can be enabled and device permissions are shown',
      (tester) async {
    final preferences = AppPreferences(store: _MemoryPreferenceStore());
    await preferences.setLanguage('en');
    final authenticator = _FakeAuthenticator();
    final permissions = _FakePermissionService();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        home: PrivacySecurityScreen(
          preferences: preferences,
          authenticator: authenticator,
          permissionService: permissions,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Allowed'), findsNWidgets(2));
    expect(find.text('Not allowed'), findsOneWidget);

    await tester.tap(find.byKey(const Key('app-lock-toggle')));
    await tester.pumpAndSettle();

    expect(preferences.appLockEnabled, isTrue);
    expect(authenticator.authenticationCount, 1);

    await tester.ensureVisible(find.byKey(const Key('open-app-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-app-settings')));
    await tester.pumpAndSettle();
    expect(permissions.settingsOpened, isTrue);
  });

  testWidgets('app lock remains disabled if device auth is cancelled',
      (tester) async {
    final preferences = AppPreferences(store: _MemoryPreferenceStore());
    await preferences.setLanguage('en');
    final authenticator = _FakeAuthenticator()..authenticated = false;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        home: PrivacySecurityScreen(
          preferences: preferences,
          authenticator: authenticator,
          permissionService: _FakePermissionService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('app-lock-toggle')));
    await tester.pumpAndSettle();

    expect(preferences.appLockEnabled, isFalse);
    expect(find.text('Verification cancelled; settings were not changed.'),
        findsOneWidget);
  });
}
