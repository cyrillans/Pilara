import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../core/localization/app_strings.dart';
import '../routers/app_router.dart';
import '../services/agenda_reminder_service.dart';
import '../services/app_preferences.dart';
import '../services/google_auth_service.dart';
import '../services/pilara_api.dart';
import 'privacy_security_screen.dart';
import '../widgets/user_avatar.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    this.refreshRevision = 0,
  });

  final int refreshRevision;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _maxAvatarBytes = 512 * 1024;
  final ImagePicker _imagePicker = ImagePicker();
  bool _notificationEnabled = AppPreferences.instance.notificationsEnabled;
  bool _isUpdatingNotifications = false;
  bool _isUploadingAvatar = false;
  AppUser? _user;
  ActivitySummary? _activitySummary;
  AppStrings _strings = const AppStrings(0);

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshRevision != widget.refreshRevision) {
      _loadProfile();
    }
  }

  Future<void> _loadProfile() async {
    try {
      final results = await Future.wait<Object>([
        PilaraApi.instance.currentUser(),
        PilaraApi.instance.activities(),
      ]);
      if (!mounted) return;
      setState(() {
        _user = results[0] as AppUser;
        _activitySummary = results[1] as ActivitySummary;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_strings.t('profile_load_failed')}: $error'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    _strings = AppStrings(locale.languageCode == 'en' ? 1 : 0);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            20,
            18,
            20,
            32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 24),
              _buildProfileCard(),
              const SizedBox(height: 26),
              _buildSectionTitle(_strings.t('account')),
              const SizedBox(height: 10),
              _buildAccountSection(),
              const SizedBox(height: 24),
              _buildSectionTitle(_strings.t('preferences')),
              const SizedBox(height: 10),
              _buildPreferenceSection(),
              const SizedBox(height: 24),
              _buildSectionTitle(_strings.t('help_info')),
              const SizedBox(height: 10),
              _buildHelpSection(),
              const SizedBox(height: 26),
              _buildLogoutButton(),
              const SizedBox(height: 18),
              Center(
                child: Column(
                  children: [
                    Text(
                      'Pilara',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _strings.t('version'),
                      style: TextStyle(
                        fontSize: 10,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showHelpCenter() async {
    final questions = [
      MapEntry('help_google_question', 'help_google_answer'),
      MapEntry('help_pilala_question', 'help_pilala_answer'),
      MapEntry('help_scan_question', 'help_scan_answer'),
      MapEntry('help_points_question', 'help_points_answer'),
      MapEntry('help_learning_question', 'help_learning_answer'),
      MapEntry('help_events_question', 'help_events_answer'),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final colors = Theme.of(sheetContext).colorScheme;
        return FractionallySizedBox(
          heightFactor: 0.9,
          child: Container(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _strings.t('help_center'),
                              style: Theme.of(sheetContext)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _strings.t('help_center_intro'),
                              style: Theme.of(sheetContext)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: colors.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: _strings.t('close'),
                        onPressed: () => Navigator.pop(sheetContext),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: colors.outlineVariant),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemCount: questions.length,
                    itemBuilder: (context, index) {
                      final question = questions[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        elevation: 0,
                        color: colors.surfaceContainerLow,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: colors.outlineVariant),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ExpansionTile(
                          tilePadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            16,
                            0,
                            16,
                            16,
                          ),
                          title: Text(
                            _strings.t(question.key),
                            style: TextStyle(
                              color: colors.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _strings.t(question.value),
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  height: 1.5,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _strings.t('profile'),
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            color: colors.onSurface,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          _strings.t('profile_manage'),
          style: TextStyle(
            fontSize: 14,
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // PROFILE CARD
  // ============================================================

  Widget _buildProfileCard() {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: colors.outlineVariant,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Stack(
                children: [
                  Tooltip(
                    message: _strings.t('avatar_edit'),
                    child: InkWell(
                      onTap: _isUploadingAvatar ? null : _changeAvatar,
                      borderRadius: BorderRadius.circular(36),
                      child: Container(
                        width: 72,
                        height: 72,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE4F5EC),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFBFE4CE),
                            width: 2,
                          ),
                        ),
                        child: UserAvatar(
                          avatarUrl: _user?.avatarUrl,
                          iconSize: 39,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 1,
                    child: GestureDetector(
                      onTap: _isUploadingAvatar ? null : _changeAvatar,
                      child: Container(
                        width: 23,
                        height: 23,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E8E5A),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.edit_rounded,
                          size: 11,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  if (_isUploadingAvatar)
                    Positioned.fill(
                      child: ClipOval(
                        child: ColoredBox(
                          color: Colors.black54,
                          child: Center(
                            child: SizedBox(
                              width: 25,
                              height: 25,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Theme.of(context).colorScheme.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _user?.name ?? _strings.t('profile_loading'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      _user?.bio.isNotEmpty == true
                          ? _user!.bio
                          : _strings.t('profile_default'),
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: 7),
                    Row(
                      children: [
                        Icon(
                          Icons.email_outlined,
                          size: 13,
                          color: colors.onSurfaceVariant,
                        ),
                        SizedBox(width: 4),
                        Text(
                          _user?.email ?? '',
                          style: TextStyle(
                            fontSize: 10,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            height: 1,
            color: colors.outlineVariant,
          ),
          const SizedBox(height: 17),
          Row(
            children: [
              Expanded(
                child: _profileStat(
                  icon: Icons.stars_rounded,
                  value: _activitySummary?.totalPoints.toString() ?? '—',
                  label: _strings.t('points_label'),
                ),
              ),
              Container(
                width: 1,
                height: 38,
                color: colors.outlineVariant,
              ),
              Expanded(
                child: _profileStat(
                  icon: Icons.workspace_premium_rounded,
                  value: _activitySummary == null
                      ? '${_strings.t('level')} —'
                      : '${_strings.t('level')} ${_activitySummary!.level}',
                  label: _strings.t('level'),
                ),
              ),
              Container(
                width: 1,
                height: 38,
                color: colors.outlineVariant,
              ),
              Expanded(
                child: _profileStat(
                  icon: Icons.local_fire_department_rounded,
                  value: _activitySummary == null
                      ? '—'
                      : '${_activitySummary!.currentDepositStreak}',
                  label: _strings.t('streak'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _changeAvatar() async {
    if (_isUploadingAvatar) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Text(
                _strings.t('avatar_select_source'),
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: Text(_strings.t('avatar_take_photo')),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(_strings.t('avatar_choose_gallery')),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    try {
      final image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (image == null || !mounted) return;
      setState(() => _isUploadingAvatar = true);

      final imageBytes = await image.readAsBytes();
      if (!mounted) return;
      if (imageBytes.length > _maxAvatarBytes) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_strings.t('avatar_too_large'))),
        );
        return;
      }

      final updatedUser = await PilaraApi.instance.updateAvatar(
        imageBytes: imageBytes,
        contentType: 'image/jpeg',
      );
      if (!mounted) return;
      setState(() => _user = updatedUser);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_strings.t('avatar_updated'))),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_strings.t('avatar_upload_failed')}: $error'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  // ============================================================
  // PROFILE STAT
  // ============================================================

  Widget _profileStat({
    required IconData icon,
    required String value,
    required String label,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        Icon(
          icon,
          size: 19,
          color: const Color(0xFF1E8E5A),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 9,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }

  // ============================================================
  // ACCOUNT
  // ============================================================

  Widget _buildAccountSection() {
    return _buildMenuContainer(
      children: [
        _buildMenuItem(
          icon: Icons.person_outline_rounded,
          iconBackground: const Color(0xFFE8F5ED),
          iconColor: const Color(0xFF1E8E5A),
          title: _strings.t('edit_profile'),
          subtitle: _strings.t('profile_info'),
          onTap: _editProfile,
        ),
        _buildDivider(),
        _buildMenuItem(
          icon: Icons.email_outlined,
          iconBackground: const Color(0xFFEAF1FB),
          iconColor: const Color(0xFF4A78B8),
          title: _strings.t('email_account'),
          subtitle: _strings.t('login_info'),
          onTap: _showAccountInfo,
        ),
      ],
    );
  }

  // ============================================================
  // PREFERENSI
  // ============================================================

  Widget _buildPreferenceSection() {
    return _buildMenuContainer(
      children: [
        _buildNotificationItem(),
        _buildDivider(),
        _buildThemePreference(),
        _buildDivider(),
        _buildMenuItem(
          icon: Icons.language_rounded,
          iconBackground: const Color(0xFFE9F2F8),
          iconColor: const Color(0xFF4B829E),
          title: _strings.t('language'),
          subtitle: AppPreferences.instance.language.value == 1
              ? _strings.t('language_english')
              : _strings.t('language_indonesian'),
          onTap: _showLanguagePicker,
        ),
      ],
    );
  }

  Widget _buildThemePreference() {
    final preferences = AppPreferences.instance;
    final isDarkMode = preferences.isDarkMode;
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              Icons.dark_mode_outlined,
              color: colors.onSecondaryContainer,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _strings.t('display'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _strings.t(
                    isDarkMode ? 'mode_dark_active' : 'mode_light_active',
                  ),
                  style: TextStyle(
                    fontSize: 10,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: isDarkMode,
            onChanged: _setDarkMode,
          ),
        ],
      ),
    );
  }

  Future<void> _setDarkMode(bool enabled) async {
    try {
      await AppPreferences.instance.setDarkMode(enabled);
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  Future<void> _showLanguagePicker() async {
    final currentLanguage =
        AppPreferences.instance.language.value == 1 ? 'en' : 'id';
    final selectedLanguage = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(_strings.t('select_language')),
        children: [
          RadioGroup<String>(
            groupValue: currentLanguage,
            onChanged: (value) => Navigator.pop(context, value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RadioListTile<String>(
                  value: 'id',
                  title: Text(_strings.t('language_indonesian')),
                ),
                RadioListTile<String>(
                  value: 'en',
                  title: Text(_strings.t('language_english')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (selectedLanguage == null) return;

    try {
      await AppPreferences.instance.setLanguage(selectedLanguage);
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
    }
  }

  // ============================================================
  // NOTIFICATION
  // ============================================================

  Widget _buildNotificationItem() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 13,
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4DD),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              color: Color(0xFFE3A11B),
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _strings.t('notifications'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  _strings.t('notification_description'),
                  style: TextStyle(
                    fontSize: 10,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: _notificationEnabled,
            activeTrackColor: Theme.of(context).colorScheme.primary,
            onChanged:
                _isUpdatingNotifications ? null : _setNotificationsEnabled,
          ),
        ],
      ),
    );
  }

  Future<void> _setNotificationsEnabled(bool enabled) async {
    setState(() => _isUpdatingNotifications = true);
    try {
      if (enabled) {
        final hasPermission =
            await AgendaReminderService.instance.requestPermission();
        if (!hasPermission) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(_strings.t('notification_permission_required')),
              ),
            );
          }
          return;
        }
        final agendaItems = await PilaraApi.instance.agendaItems();
        await AgendaReminderService.instance.sync(
          agendaItems,
          canSchedule: true,
        );
      } else {
        await AgendaReminderService.instance.cancelAll();
      }

      await AppPreferences.instance.setNotificationsEnabled(enabled);
      if (mounted) setState(() => _notificationEnabled = enabled);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_strings.t('notification_update_failed')}: $error'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isUpdatingNotifications = false);
    }
  }

  Future<void> _showAccountInfo() async {
    final user = _user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_strings.t('profile_not_loaded'))),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_strings.t('email_account')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_strings.t('registered_email')),
            const SizedBox(height: 8),
            SelectableText(
              user.email,
              style: Theme.of(dialogContext).textTheme.titleMedium,
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              try {
                await Clipboard.setData(ClipboardData(text: user.email));
                if (!mounted || !dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(_strings.t('email_copied'))),
                );
              } catch (error) {
                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(
                    content: Text('${_strings.t('copy_email_failed')}: $error'),
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy_rounded),
            label: Text(_strings.t('copy_email')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_strings.t('close')),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // HELP
  // ============================================================

  Widget _buildHelpSection() {
    return _buildMenuContainer(
      children: [
        _buildMenuItem(
          icon: Icons.help_outline_rounded,
          iconBackground: const Color(0xFFEAF4FB),
          iconColor: const Color(0xFF4D87A9),
          title: _strings.t('help_center'),
          subtitle: _strings.t('help_description'),
          onTap: _showHelpCenter,
        ),
        _buildDivider(),
        _buildMenuItem(
          icon: Icons.shield_outlined,
          iconBackground: const Color(0xFFEFF3EC),
          iconColor: const Color(0xFF61795D),
          title: _strings.t('privacy_security'),
          subtitle: _strings.t('privacy_description'),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const PrivacySecurityScreen(),
              ),
            );
          },
        ),
        _buildDivider(),
        _buildMenuItem(
          icon: Icons.info_outline_rounded,
          iconBackground: const Color(0xFFF0F0F0),
          iconColor: const Color(0xFF6E746F),
          title: _strings.t('about'),
          subtitle: _strings.t('about_description'),
          onTap: () {
            _showAboutPilara();
          },
        ),
      ],
    );
  }

  // ============================================================
  // MENU CONTAINER
  // ============================================================

  Widget _buildMenuContainer({
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        children: children,
      ),
    );
  }

  // ============================================================
  // MENU ITEM
  // ============================================================

  Widget _buildMenuItem({
    required IconData icon,
    required Color iconBackground,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(21),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 13,
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: iconBackground,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                icon,
                color: iconColor,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: colors.onSurfaceVariant,
              size: 21,
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // DIVIDER
  // ============================================================

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.only(left: 69),
      child: Divider(
        height: 1,
        thickness: 1,
        color: Theme.of(context).colorScheme.outlineVariant,
      ),
    );
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  Widget _buildLogoutButton() {
    return InkWell(
      onTap: _showLogoutDialog,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          vertical: 15,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Theme.of(context).colorScheme.error.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.logout_rounded,
              size: 19,
              color: Theme.of(context).colorScheme.error,
            ),
            SizedBox(width: 8),
            Text(
              _strings.t('logout'),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editProfile() async {
    final user = _user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_strings.t('profile_not_loaded'))),
      );
      return;
    }
    final nameController = TextEditingController(text: user.name);
    final bioController = TextEditingController(text: user.bio);
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_strings.t('edit_profile')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(labelText: _strings.t('name')),
            ),
            TextField(
              controller: bioController,
              maxLength: 280,
              decoration: InputDecoration(labelText: _strings.t('bio')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_strings.t('cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_strings.t('save')),
          ),
        ],
      ),
    );
    if (shouldSave != true) {
      nameController.dispose();
      bioController.dispose();
      return;
    }
    try {
      final updated = await PilaraApi.instance.updateProfile(
        name: nameController.text.trim(),
        bio: bioController.text.trim(),
      );
      if (mounted) setState(() => _user = updated);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${_strings.t('profile_update_failed')}: $error'),
          ),
        );
      }
    } finally {
      nameController.dispose();
      bioController.dispose();
    }
  }

  // ============================================================
  // ABOUT
  // ============================================================

  void _showAboutPilara() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            _strings.t('about'),
            style: const TextStyle(
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(
            _strings.t('about_description_full'),
            style: const TextStyle(
              height: 1.5,
              fontSize: 13,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: Text(
                _strings.t('close'),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // LOGOUT DIALOG
  // ============================================================

  void _showLogoutDialog() {
    final navigator = Navigator.of(context);
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(23),
          ),
          title: Text(
            _strings.t('logout_confirm'),
            style: TextStyle(
              fontWeight: FontWeight.w800,
            ),
          ),
          content: Text(
            _strings.t('logout_prompt'),
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: Text(
                _strings.t('cancel'),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                try {
                  await GoogleAuthService.instance.signOut();
                  await PilaraApi.instance.logout();
                  if (!mounted) return;
                  navigator.pushNamedAndRemoveUntil(
                    AppRouter.signin,
                    (_) => false,
                  );
                } catch (error) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '${_strings.t('logout_failed')}: $error',
                      ),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(_strings.t('logout_action')),
            ),
          ],
        );
      },
    );
  }
}
