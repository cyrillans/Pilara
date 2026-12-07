import 'dart:async';

import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../core/localization/app_strings.dart';
import '../services/app_lock_authenticator.dart';
import '../services/app_preferences.dart';
import '../services/device_permission_service.dart';

class PrivacySecurityScreen extends StatefulWidget {
  const PrivacySecurityScreen({
    this.preferences,
    this.authenticator,
    this.permissionService,
    super.key,
  });

  final AppPreferences? preferences;
  final AppLockAuthenticator? authenticator;
  final DevicePermissionService? permissionService;

  @override
  State<PrivacySecurityScreen> createState() => _PrivacySecurityScreenState();
}

class _PrivacySecurityScreenState extends State<PrivacySecurityScreen>
    with WidgetsBindingObserver {
  late final AppPreferences _preferences =
      widget.preferences ?? AppPreferences.instance;
  late final AppLockAuthenticator _authenticator =
      widget.authenticator ?? LocalAppLockAuthenticator.instance;
  late final DevicePermissionService _permissionService =
      widget.permissionService ??
          PermissionHandlerDevicePermissionService.instance;

  Map<DevicePermission, bool> _permissionStatuses = const {};
  bool _isCheckingPermissions = false;
  bool _isUpdatingAppLock = false;
  String? _permissionError;

  @override
  void initState() {
    super.initState();
    _preferences.addListener(_onPreferencesChanged);
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshPermissions());
  }

  @override
  void dispose() {
    _preferences.removeListener(_onPreferencesChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshPermissions());
    }
  }

  void _onPreferencesChanged() {
    if (mounted) setState(() {});
  }

  AppStrings get _strings => AppStrings(_preferences.language.value);

  Future<void> _refreshPermissions() async {
    if (_isCheckingPermissions) return;
    setState(() {
      _isCheckingPermissions = true;
      _permissionError = null;
    });

    try {
      final statuses = await _permissionService.checkStatuses();
      if (!mounted) return;
      setState(() => _permissionStatuses = statuses);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _permissionError =
          '${_strings.t('permission_check_failed')}: $error');
    } finally {
      if (mounted) setState(() => _isCheckingPermissions = false);
    }
  }

  Future<void> _setAppLockEnabled(bool enabled) async {
    if (_isUpdatingAppLock) return;
    setState(() => _isUpdatingAppLock = true);

    try {
      if (!await _authenticator.isDeviceSupported()) {
        _showMessage(_strings.t('app_lock_unsupported'));
        return;
      }

      final authenticated = await _authenticator.authenticate(
        localizedReason: _strings.t('app_lock_auth_reason'),
      );
      if (!authenticated) {
        _showMessage(_strings.t('app_lock_auth_cancelled'));
        return;
      }

      await _preferences.setAppLockEnabled(enabled);
    } on LocalAuthException catch (error) {
      _showMessage('${_strings.t('app_lock_auth_failed')}: ${error.code}');
    } on Exception catch (error) {
      _showMessage('${_strings.t('app_lock_auth_failed')}: $error');
    } finally {
      if (mounted) setState(() => _isUpdatingAppLock = false);
    }
  }

  Future<void> _openDeviceSettings() async {
    try {
      final opened = await _permissionService.openSettings();
      if (!opened && mounted) {
        _showMessage(_strings.t('open_device_settings_failed'));
      }
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          '${_strings.t('open_device_settings_failed')}: $error',
        );
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = _strings;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.t('privacy_security')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Text(
            strings.t('privacy_description'),
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 18),
          Card(
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile.adaptive(
              key: const Key('app-lock-toggle'),
              value: _preferences.appLockEnabled,
              onChanged: _isUpdatingAppLock ? null : _setAppLockEnabled,
              secondary: Icon(
                Icons.lock_outline_rounded,
                color: colors.primary,
              ),
              title: Text(strings.t('app_lock_title')),
              subtitle: Text(strings.t('app_lock_description')),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            strings.t('permission_section_title'),
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            strings.t('permission_section_description'),
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _permissionTile(
                  permission: DevicePermission.camera,
                  icon: Icons.camera_alt_outlined,
                  title: strings.t('permission_camera'),
                  description: strings.t('permission_camera_description'),
                ),
                const Divider(height: 1, indent: 64),
                _permissionTile(
                  permission: DevicePermission.location,
                  icon: Icons.location_on_outlined,
                  title: strings.t('permission_location'),
                  description: strings.t('permission_location_description'),
                ),
                const Divider(height: 1, indent: 64),
                _permissionTile(
                  permission: DevicePermission.notifications,
                  icon: Icons.notifications_none_rounded,
                  title: strings.t('permission_notifications'),
                  description:
                      strings.t('permission_notifications_description'),
                ),
                if (_permissionError case final error?) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Text(
                      error,
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      key: const Key('open-app-settings'),
                      onPressed: _openDeviceSettings,
                      icon: const Icon(Icons.settings_outlined),
                      label: Text(strings.t('open_device_settings')),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _permissionTile({
    required DevicePermission permission,
    required IconData icon,
    required String title,
    required String description,
  }) {
    final colors = Theme.of(context).colorScheme;
    final granted = _permissionStatuses[permission];
    final statusLabel = _isCheckingPermissions
        ? _strings.t('permission_checking')
        : granted == true
            ? _strings.t('permission_granted')
            : _strings.t('permission_not_granted');
    return ListTile(
      leading: Icon(icon, color: colors.primary),
      title: Text(title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(description),
          Text(
            statusLabel,
            style: TextStyle(
              color: granted == true ? colors.primary : colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
