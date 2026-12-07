import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../core/localization/app_strings.dart';
import '../services/app_lock_authenticator.dart';
import '../services/app_preferences.dart';

class AppLockGate extends StatefulWidget {
  const AppLockGate({
    required this.child,
    this.preferences,
    this.authenticator,
    super.key,
  });

  final Widget child;
  final AppPreferences? preferences;
  final AppLockAuthenticator? authenticator;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  static const _lockAfter = Duration(minutes: 1);

  late final AppPreferences _preferences =
      widget.preferences ?? AppPreferences.instance;
  late final AppLockAuthenticator _authenticator =
      widget.authenticator ?? LocalAppLockAuthenticator.instance;

  bool _isLocked = false;
  bool _isAuthenticating = false;
  String? _errorMessage;
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    _isLocked = _preferences.appLockEnabled;
    _preferences.addListener(_onPreferencesChanged);
    WidgetsBinding.instance.addObserver(this);
    if (_isLocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _authenticateToUnlock();
      });
    }
  }

  @override
  void dispose() {
    _preferences.removeListener(_onPreferencesChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _backgroundedAt ??= DateTime.now();
      return;
    }
    if (state != AppLifecycleState.resumed) return;

    final backgroundedAt = _backgroundedAt;
    _backgroundedAt = null;
    if (_isAuthenticating ||
        _isLocked ||
        !_preferences.appLockEnabled ||
        backgroundedAt == null ||
        DateTime.now().difference(backgroundedAt) < _lockAfter) {
      return;
    }

    setState(() {
      _isLocked = true;
      _errorMessage = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _authenticateToUnlock();
    });
  }

  void _onPreferencesChanged() {
    if (!mounted) return;
    if (!_preferences.appLockEnabled) {
      _backgroundedAt = null;
      setState(() {
        _isLocked = false;
        _errorMessage = null;
      });
    } else {
      setState(() {});
    }
  }

  Future<void> _authenticateToUnlock() async {
    if (!_isLocked || _isAuthenticating) return;
    setState(() {
      _isAuthenticating = true;
      _errorMessage = null;
    });

    final strings = _strings(context);
    try {
      final authenticated = await _authenticator.authenticate(
        localizedReason: strings.t('app_lock_unlock_reason'),
      );
      if (!mounted) return;
      setState(() {
        _isLocked = !authenticated;
        _errorMessage =
            authenticated ? null : strings.t('app_lock_auth_failed');
      });
    } on LocalAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = '${strings.t('app_lock_auth_failed')}: ${error.code}';
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = '${strings.t('app_lock_auth_failed')}: $error';
      });
    } finally {
      if (mounted) setState(() => _isAuthenticating = false);
    }
  }

  AppStrings _strings(BuildContext context) {
    final languageCode = Localizations.localeOf(context).languageCode;
    return AppStrings(languageCode == 'en' ? 1 : 0);
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLocked) return widget.child;

    final strings = _strings(context);
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: false,
      child: Material(
        color: colors.surface,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 56,
                      color: colors.primary,
                    ),
                    const SizedBox(height: 18),
                    Text(
                      strings.t('app_lock_screen_title'),
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      strings.t('app_lock_screen_description'),
                      textAlign: TextAlign.center,
                    ),
                    if (_errorMessage != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        _errorMessage!,
                        style: TextStyle(color: colors.error),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed:
                          _isAuthenticating ? null : _authenticateToUnlock,
                      icon: _isAuthenticating
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.fingerprint_rounded),
                      label: Text(strings.t('app_lock_unlock')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
