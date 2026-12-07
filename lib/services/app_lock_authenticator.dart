import 'package:local_auth/local_auth.dart';

abstract interface class AppLockAuthenticator {
  Future<bool> isDeviceSupported();
  Future<bool> authenticate({required String localizedReason});
}

class LocalAppLockAuthenticator implements AppLockAuthenticator {
  LocalAppLockAuthenticator._();

  static final instance = LocalAppLockAuthenticator._();

  final LocalAuthentication _localAuthentication = LocalAuthentication();

  @override
  Future<bool> isDeviceSupported() => _localAuthentication.isDeviceSupported();

  @override
  Future<bool> authenticate({required String localizedReason}) {
    return _localAuthentication.authenticate(
      localizedReason: localizedReason,
      persistAcrossBackgrounding: true,
    );
  }
}
