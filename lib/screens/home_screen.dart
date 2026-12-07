import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../routers/app_router.dart';
import '../services/app_preferences.dart';
import '../services/pilara_api.dart';
import '../widgets/pilara_chat_sheet.dart';
import '../widgets/user_avatar.dart';
import 'camera_screen.dart';
import 'profile_screen.dart';
import 'pilah_screen.dart';
import 'belajar_screen.dart';
import 'agenda_screen.dart';
import 'deposit_screen.dart';
import 'guide_screen.dart';
import 'impact_calculator_screen.dart';
import 'points_guide_screen.dart';
import 'riwayat_screen.dart';
import 'weekly_challenge_screen.dart';

// ==================================================================
// PALET WARNA (Terintegrasi dengan AppColors)
// ==================================================================

const Color _kDarkText = Color(0xFF1F2A24);
const Color _kMutedText = Color(0xFF6B7A72);
const Color _kBorderColor = Color(0xFFEBF2EC);

// ==================================================================
// STATE BAHASA
// ==================================================================

class AppStrings {
  final int lang;
  AppStrings(this.lang);

  String t(String key) {
    const id = {
      'greeting_morning': 'Selamat Pagi',
      'greeting_noon': 'Selamat Siang',
      'greeting_evening': 'Selamat Sore',
      'greeting_night': 'Selamat Malam',
      'nav_home': 'Beranda',
      'nav_find': 'Cari Titik',
      'nav_learn': 'Belajar',
      'nav_profile': 'Profil',
      'weekly_challenge': 'Tantangan Mingguan',
      'sustainability_tips': 'Tips Ramah Lingkungan',
      'show_all': 'Lihat semua',
      'waste_category': 'Kategori Sampah',
      'recycled': 'Setoran',
      'co2_saved': 'Estimasi CO₂e dihindari',
      'points': 'Poin',
      'article_food': 'Dari Kebun ke Meja: Belanja Minim Sampah',
      'article_eco': 'Tips Rumah Ramah Lingkungan',
      'category_food': 'Makanan',
      'category_eco': 'Gaya Hidup',
      'duration_12': '12 mnt',
      'duration_5': '5 mnt',
      'notif_title': 'Notifikasi',
      'notif_empty': 'Belum ada pengingat agenda mendatang',
      'notif_desc': 'Pengingat dari jadwal agenda akan muncul di sini.',
      'notif_disabled': 'Notifikasi agenda sedang dinonaktifkan',
      'notif_disabled_desc':
          'Aktifkan di Profil > Preferensi > Notifikasi untuk menerima pengingat.',
      'notif_error': 'Jadwal pengingat gagal dimuat.',
      'notif_retry': 'Coba lagi',
      'notif_reminder': 'Pengingat',
      'notif_at_start': 'Saat jadwal dimulai',
      'notif_minutes_before': 'menit sebelumnya',
      'community_title': 'Komunitas',
      'community_desc': 'Aksi bersih-bersih pantai di Bali. Ayo ikut!',
      'community_detail': 'Lihat detail',
      'join': 'Ikut Tantangan',
      'joined': 'Diikuti',
      'level_badge': 'Level',
      'how_to_earn': 'Cara Poin',
      'history': 'Riwayat',
      'impact_calc': 'Kalkulator',
      'challenge': 'Challenge',
      'agenda': 'Agenda',
      'deposit_shortcut': 'Setor',
      'guide': 'Panduan',
      'progress_level': 'Level 1 dimulai dari 100 poin',
      'scan_first': 'Scan Sampah',
      'waste_organic': 'Organik',
      'waste_inorganic': 'Anorganik',
      'waste_b3': 'B3',
      'waste_other': 'Residu',
      'waste_organic_sub': 'Sisa makanan, daun',
      'waste_inorganic_sub': 'Plastik, kaleng, kertas',
      'waste_b3_sub': 'Baterai, lampu, obat',
      'waste_other_sub': 'Popok, tisu bekas',
      'banner_title': 'Bingung memilah?',
      'banner_desc': 'Scan sampahmu, Pilara kasih tahu kategorinya.',
      'banner_btn': 'Scan',
      'ev1_title': 'Aksi Bersih Pantai Kuta',
      'ev1_loc': 'Pantai Kuta, Bali',
      'ev2_title': 'Workshop Kompos untuk Pemula',
      'ev2_loc': 'Online • Zoom',
      'month_nov': 'Nov',
      'month_dec': 'Des',
      'going': 'ikut',
      'join_short': 'Ikut',
      'leave_short': 'Batal',
      'event_full': 'Penuh',
      'events_empty': 'Segera hadir di versi mendatang.',
      'events_load_error': 'Acara gagal dimuat. Coba lagi.',
      'retry': 'Coba lagi',
      'ev3_title': 'Setor Bareng Bank Sampah',
      'ev3_loc': 'Bank Sampah Melati',
    };
    const en = {
      'greeting_morning': 'Good Morning',
      'greeting_noon': 'Good Afternoon',
      'greeting_evening': 'Good Evening',
      'greeting_night': 'Good Night',
      'nav_home': 'Home',
      'nav_find': 'Find Point',
      'nav_learn': 'Learn',
      'nav_profile': 'Profile',
      'weekly_challenge': 'Weekly Challenge',
      'sustainability_tips': 'Sustainability Tips',
      'show_all': 'Show all',
      'waste_category': 'Waste Category',
      'recycled': 'Deposits',
      'co2_saved': 'Estimated avoided CO₂e',
      'points': 'Points',
      'article_food': 'From Farm to Fork: Zero-Waste Shopping',
      'article_eco': 'Eco-Friendly Home Hacks',
      'category_food': 'Food',
      'category_eco': 'Eco-living',
      'duration_12': '12 min',
      'duration_5': '5 min',
      'notif_title': 'Notifications',
      'notif_empty': 'No upcoming agenda reminders',
      'notif_desc': 'Reminders from your agenda schedules will appear here.',
      'notif_disabled': 'Agenda notifications are turned off',
      'notif_disabled_desc':
          'Enable them in Profile > Preferences > Notifications to receive reminders.',
      'notif_error': 'Could not load agenda reminders.',
      'notif_retry': 'Retry',
      'notif_reminder': 'Reminder',
      'notif_at_start': 'At start time',
      'notif_minutes_before': 'minutes before',
      'community_title': 'Community',
      'community_desc': 'Beach clean-up in Bali. Join us!',
      'community_detail': 'View detail',
      'join': 'Join Challenge',
      'joined': 'Joined',
      'level_badge': 'Level',
      'how_to_earn': 'How to Earn',
      'history': 'History',
      'impact_calc': 'Calculator',
      'challenge': 'Challenge',
      'agenda': 'Agenda',
      'deposit_shortcut': 'Deposit',
      'guide': 'Guide',
      'progress_level': 'Level 1 starts at 100 points',
      'scan_first': 'Scan Waste',
      'waste_organic': 'Organic',
      'waste_inorganic': 'Inorganic',
      'waste_b3': 'Hazardous',
      'waste_other': 'Residual',
      'waste_organic_sub': 'Food scraps, leaves',
      'waste_inorganic_sub': 'Plastic, cans, paper',
      'waste_b3_sub': 'Batteries, lamps, meds',
      'waste_other_sub': 'Diapers, used tissues',
      'banner_title': 'Confused about sorting?',
      'banner_desc': 'Scan your waste, Pilara will tell you the category.',
      'banner_btn': 'Scan',
      'ev1_title': 'Kuta Beach Clean-up',
      'ev1_loc': 'Kuta Beach, Bali',
      'ev2_title': 'Composting Workshop for Beginners',
      'ev2_loc': 'Online • Zoom',
      'month_nov': 'Nov',
      'month_dec': 'Dec',
      'going': 'going',
      'join_short': 'Join',
      'leave_short': 'Leave',
      'event_full': 'Full',
      'events_empty': 'Coming in a future version.',
      'events_load_error': 'Events failed to load. Tap to retry.',
      'retry': 'Retry',
      'ev3_title': 'Group Drop-off at Waste Bank',
      'ev3_loc': 'Melati Waste Bank',
    };
    return (lang == 0 ? id : en)[key] ?? key;
  }
}

// ==================================================================
// DATA PLACEHOLDER
// ==================================================================

// ==================================================================
// HOME SCREEN
// ==================================================================

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int currentIndex = 0;
  int _profileRefreshRevision = 0;
  final _homeKey = GlobalKey<_HomeContentState>();

  void _goTo(int index) {
    if (index == 0 && currentIndex != 0) {
      _homeKey.currentState?._loadDashboard();
      _homeKey.currentState?._loadEvents();
      _homeKey.currentState?._loadNotifications();
    }
    if (index == 4 && currentIndex != 4) {
      _profileRefreshRevision++;
    }
    setState(() => currentIndex = index);
  }

  List<Widget> get pages => [
        HomeContent(key: _homeKey, onNavigateTab: _goTo),
        const CameraScreen(),
        const PilahScreen(),
        const LearnScreen(),
        ProfileScreen(refreshRevision: _profileRefreshRevision),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: IndexedStack(index: currentIndex, children: pages),
      bottomNavigationBar: ValueListenableBuilder<int>(
        valueListenable: appLanguage,
        builder: (context, lang, _) {
          return _BottomBar(
            currentIndex: currentIndex,
            onTap: _goTo,
            lang: lang,
          );
        },
      ),
    );
  }
}

// ==================================================================
// BOTTOM BAR
// ==================================================================

class _BottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final int lang;

  const _BottomBar({
    required this.currentIndex,
    required this.onTap,
    required this.lang,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(lang);

    return SafeArea(
      top: false,
      child: SizedBox(
        height: 100,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 16,
              right: 16,
              bottom: 10,
              height: 66,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0A000000),
                      blurRadius: 20,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    _NavItem(
                      label: s.t('nav_home'),
                      icon: Icons.home_outlined,
                      selectedIcon: Icons.home_rounded,
                      selected: currentIndex == 0,
                      onTap: () => onTap(0),
                    ),
                    _NavItem(
                      label: s.t('nav_find'),
                      icon: Icons.location_on_outlined,
                      selectedIcon: Icons.location_on_rounded,
                      selected: currentIndex == 2,
                      onTap: () => onTap(2),
                    ),
                    const SizedBox(width: 72),
                    _NavItem(
                      label: s.t('nav_learn'),
                      icon: Icons.menu_book_outlined,
                      selectedIcon: Icons.menu_book_rounded,
                      selected: currentIndex == 3,
                      onTap: () => onTap(3),
                    ),
                    _NavItem(
                      label: s.t('nav_profile'),
                      icon: Icons.person_outline_rounded,
                      selectedIcon: Icons.person_rounded,
                      selected: currentIndex == 4,
                      onTap: () => onTap(4),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 36,
              left: 0,
              right: 0,
              child: Center(
                child: Tooltip(
                  message: lang == 0 ? 'Pilah Sampah' : 'Sort Waste',
                  child: GestureDetector(
                    onTap: () => onTap(1),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppColors.primaryGreen,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.background,
                          width: 5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                AppColors.primaryGreen.withValues(alpha: 0.3),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Icon(
                        currentIndex == 1
                            ? Icons.recycling_rounded
                            : Icons.center_focus_strong_rounded,
                        color: AppColors.white,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = selected ? colors.primary : colors.onSurfaceVariant;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? selectedIcon : icon, size: 24, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================================================================
// WARNA AKSEN TAMBAHAN (untuk ikon & kartu berwarna)
// ==================================================================

const Color _kBlueBg = Color(0xFFE8F1FE);
const Color _kBlueFg = Color(0xFF3B82F6);
const Color _kRoseBg = Color(0xFFFDE8EC);
const Color _kRoseFg = Color(0xFFE5486A);
const Color _kGreyBg = Color(0xFFEEF1EF);

// ==================================================================
// TOMBOL REUSABLE
// Dibuat dari Material + InkWell supaya tidak terpengaruh
// ElevatedButtonTheme global (penyebab teks tombol terpotong).
// ==================================================================

class _AppButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final Color background;
  final Color foreground;
  final double height;
  final double fontSize;
  final double radius;

  const _AppButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.background = AppColors.primaryGreen,
    this.foreground = AppColors.white,
    this.height = 46,
    this.fontSize = 14,
    this.radius = 14,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: fontSize + 4, color: foreground),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==================================================================
// HOME CONTENT
// ==================================================================

class HomeContent extends StatefulWidget {
  final ValueChanged<int>? onNavigateTab;
  final Future<List<AgendaItem>> Function()? agendaItemsLoader;
  final bool? notificationsEnabled;

  const HomeContent({
    super.key,
    this.onNavigateTab,
    this.agendaItemsLoader,
    this.notificationsEnabled,
  });

  @override
  State<HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<HomeContent> {
  static const double _hPad = 20;
  static const double _gap = 22; // jarak antar section
  AppUser? _user;
  ActivitySummary? _activitySummary;
  WeeklyChallengeSnapshot? _weeklyChallenge;
  List<AgendaItem> _agendaNotifications = [];
  String? _notificationLoadError;
  List<CommunityEvent> _events = [];
  final Set<String> _eventActionsInProgress = {};
  bool _isLoadingEvents = true;
  String? _eventsError;
  late Future<List<ArticleMetadata>> _articlesFuture;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
    _loadEvents();
    _loadNotifications();
    _articlesFuture = PilaraApi.instance.articles();
  }

  bool get _notificationsEnabled =>
      widget.notificationsEnabled ??
      AppPreferences.instance.notificationsEnabled;

  Future<List<AgendaItem>> _fetchAgendaNotifications() async {
    if (!_notificationsEnabled) return [];
    final loader = widget.agendaItemsLoader;
    final items = loader == null
        ? await PilaraApi.instance.agendaItems()
        : await loader();
    final now = DateTime.now();
    final notifications = items.where((item) {
      final reminder = item.reminderMinutesBefore;
      return reminder != null &&
          item.startsAt.subtract(Duration(minutes: reminder)).isAfter(now);
    }).toList()
      ..sort((left, right) {
        final leftAt = left.startsAt.subtract(
          Duration(minutes: left.reminderMinutesBefore!),
        );
        final rightAt = right.startsAt.subtract(
          Duration(minutes: right.reminderMinutesBefore!),
        );
        return leftAt.compareTo(rightAt);
      });
    return notifications;
  }

  Future<void> _loadNotifications() async {
    if (!mounted) return;
    setState(() => _notificationLoadError = null);
    try {
      final notifications = await _fetchAgendaNotifications();
      if (!mounted) return;
      setState(() {
        _agendaNotifications = notifications;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _agendaNotifications = [];
        _notificationLoadError = error.toString();
      });
    }
  }

  Future<void> _showNotifications(AppStrings strings) async {
    await _loadNotifications();
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _NotificationSheet(
        s: strings,
        notifications: _agendaNotifications,
        notificationsEnabled: _notificationsEnabled,
        error: _notificationLoadError,
        loadNotifications: _fetchAgendaNotifications,
      ),
    );
  }

  Future<void> _loadEvents() async {
    if (mounted) {
      setState(() {
        _isLoadingEvents = true;
        _eventsError = null;
      });
    }
    try {
      final events = await PilaraApi.instance.events();
      if (!mounted) return;
      setState(() {
        _events = events;
        _isLoadingEvents = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _eventsError = error.toString();
        _isLoadingEvents = false;
      });
    }
  }

  Future<void> _toggleEventRegistration(CommunityEvent event) async {
    if (_eventActionsInProgress.contains(event.id)) return;
    setState(() => _eventActionsInProgress.add(event.id));
    try {
      final updated = event.isJoined
          ? await PilaraApi.instance.leaveEvent(event.id)
          : await PilaraApi.instance.joinEvent(event.id);
      if (!mounted) return;
      setState(() {
        final index = _events.indexWhere((item) => item.id == event.id);
        if (index != -1) _events[index] = updated;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())),
      );
      await _loadEvents();
    } finally {
      if (mounted) {
        setState(() => _eventActionsInProgress.remove(event.id));
      }
    }
  }

  Future<void> _loadDashboard() async {
    try {
      final results = await Future.wait<Object>([
        PilaraApi.instance.currentUser(),
        PilaraApi.instance.weeklyChallenge(),
      ]);
      final activitySummary = await PilaraApi.instance.activities();
      if (!mounted) return;
      setState(() {
        _user = results[0] as AppUser;
        _weeklyChallenge = results[1] as WeeklyChallengeSnapshot;
        _activitySummary = activitySummary;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          action: SnackBarAction(
            label: appLanguage.value == 1 ? 'Retry' : 'Coba lagi',
            onPressed: _loadDashboard,
          ),
        ),
      );
    }
  }

  String _greeting(AppStrings s) {
    final hour = DateTime.now().hour;
    if (hour < 11) return s.t('greeting_morning');
    if (hour < 15) return s.t('greeting_noon');
    if (hour < 18) return s.t('greeting_evening');
    return s.t('greeting_night');
  }

  Widget _px(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: _hPad),
        child: child,
      );

  Widget _section(
    String title,
    Widget child, {
    bool padChild = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _px(_SectionHeader(title)),
        const SizedBox(height: 10),
        padChild ? _px(child) : child,
      ],
    );
  }

  void _goScan() => widget.onNavigateTab?.call(1);

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final clamped = mq.textScaler.clamp(
      minScaleFactor: 0.9,
      maxScaleFactor: 1.15,
    );

    return ValueListenableBuilder<int>(
      valueListenable: appLanguage,
      builder: (context, lang, _) {
        final s = AppStrings(lang);

        return MediaQuery(
          data: mq.copyWith(textScaler: clamped),
          child: SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(top: 12, bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _px(_buildHeader(s)),
                  const SizedBox(height: 16),
                  _px(_buildHeroCard(s)),
                  const SizedBox(height: 14),
                  _px(
                    _ShortcutGrid(
                      lang: lang,
                      onAgendaReturned: _loadNotifications,
                    ),
                  ),
                  const SizedBox(height: _gap),

                  // Tantangan Mingguan
                  _section(
                    s.t('weekly_challenge'),
                    _ChallengeCard(
                      s: s,
                      challenge: _weeklyChallenge?.challenge,
                      participation: _weeklyChallenge?.participation,
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const WeeklyChallengeScreen(),
                          ),
                        );
                        if (mounted) _loadDashboard();
                      },
                    ),
                  ),
                  const SizedBox(height: _gap),

                  // Komunitas
                  _section(
                    s.t('community_title'),
                    _buildCommunity(s),
                    padChild: false,
                  ),
                  const SizedBox(height: _gap),

                  // Tips Ramah Lingkungan
                  _section(
                    s.t('sustainability_tips'),
                    _buildTips(s),
                    padChild: false,
                  ),
                  const SizedBox(height: _gap),

                  // Kategori Sampah
                  _section(
                    s.t('waste_category'),
                    _WasteCategoryGrid(lang: lang),
                  ),
                  const SizedBox(height: _gap),

                  // Banner CTA Bawah
                  _px(_BottomBanner(lang: lang, onTap: _goScan)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ----------------------------------------------------------------
  // HEADER
  // ----------------------------------------------------------------

  Widget _headerIconButton({
    required Widget child,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: _kBorderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(width: 42, height: 42, child: child),
      ),
    );
  }

  Widget _buildHeader(AppStrings s) {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.mint,
          ),
          clipBehavior: Clip.antiAlias,
          child: UserAvatar(
            avatarUrl: _user?.avatarUrl,
            iconSize: 26,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Halo, ${_user?.name ?? ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _greeting(s),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18,
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        Tooltip(
          message: 'Tanya Pilara',
          child: _headerIconButton(
            onTap: () => showPilaraChat(
              context,
              onClassificationRecorded: _loadDashboard,
            ),
            child: const Icon(
              Icons.smart_toy_outlined,
              color: AppColors.primaryGreen,
              size: 22,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: s.t('notif_title'),
          child: _headerIconButton(
            onTap: () => _showNotifications(s),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Icon(
                  Icons.notifications_none_rounded,
                  color: AppColors.primaryGreen,
                  size: 22,
                ),
                if (_agendaNotifications.isNotEmpty)
                  Positioned(
                    top: 10,
                    right: 11,
                    child: Container(
                      key: const ValueKey('home-notification-badge'),
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.white, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------------
  // HERO CARD (poin + progress + statistik + tombol scan)
  // ----------------------------------------------------------------

  Widget _decorCircle(double size, double alpha) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.white.withValues(alpha: alpha),
      ),
    );
  }

  Widget _buildHeroCard(AppStrings s) {
    final summary = _activitySummary;
    final points = summary?.totalPoints ?? 0;
    final levelLabel = summary == null
        ? '${s.t('level_badge')} —'
        : '${s.t('level_badge')} ${summary.level}';
    final levelProgress = summary == null
        ? (appLanguage.value == 0 ? 'Memuat level...' : 'Loading level...')
        : appLanguage.value == 0
            ? '${summary.pointsToNextLevel} poin lagi menuju Level ${summary.nextLevel}'
            : '${summary.pointsToNextLevel} points to Level ${summary.nextLevel}';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.primaryGreen,
        borderRadius: BorderRadius.circular(22),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(right: -30, top: -42, child: _decorCircle(110, 0.06)),
          Positioned(right: 50, bottom: -56, child: _decorCircle(84, 0.04)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Baris 1: poin + pill level
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.t('points'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.white.withValues(alpha: 0.85),
                            ),
                          ),
                          Text(
                            '$points',
                            style: const TextStyle(
                              fontSize: 32,
                              height: 1.1,
                              fontWeight: FontWeight.w800,
                              color: AppColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.military_tech_rounded,
                            size: 16,
                            color: AppColors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            levelLabel,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  levelProgress,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.white.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 10),
                // Baris 3: statistik inline
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    _InlineStat(
                      icon: Icons.recycling_rounded,
                      value: summary == null
                          ? '—'
                          : '${summary.depositedCount} • '
                              '${summary.depositedWeightKg.toStringAsFixed(2)} kg',
                      label: s.t('recycled'),
                    ),
                    _InlineStat(
                      icon: Icons.eco_rounded,
                      value: summary == null
                          ? '—'
                          : '${summary.estimatedCo2eKg.toStringAsFixed(2)} kg CO₂e',
                      label: s.t('co2_saved'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------
  // KOMUNITAS
  // ----------------------------------------------------------------

  Widget _buildCommunity(AppStrings s) {
    if (_isLoadingEvents) {
      return const SizedBox(
        height: 226,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_eventsError != null) {
      return SizedBox(
        height: 226,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(s.t('events_load_error')),
              const SizedBox(height: 4),
              Text(
                _eventsError!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: _kMutedText),
              ),
              TextButton(
                onPressed: _loadEvents,
                child: Text(s.t('retry')),
              ),
            ],
          ),
        ),
      );
    }
    if (_events.isEmpty) {
      return SizedBox(
        height: 226,
        child: Center(child: Text(s.t('events_empty'))),
      );
    }
    return SizedBox(
      height: 226,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: _hPad),
        children: _events.map((event) {
          final date = event.startsAt;
          final monthNames = s.lang == 0
              ? const [
                  'Jan',
                  'Feb',
                  'Mar',
                  'Apr',
                  'Mei',
                  'Jun',
                  'Jul',
                  'Agu',
                  'Sep',
                  'Okt',
                  'Nov',
                  'Des',
                ]
              : const [
                  'Jan',
                  'Feb',
                  'Mar',
                  'Apr',
                  'May',
                  'Jun',
                  'Jul',
                  'Aug',
                  'Sep',
                  'Oct',
                  'Nov',
                  'Dec',
                ];
          final type = switch (event.type) {
            'workshop' => _EventType.workshop,
            'bank' => _EventType.bank,
            _ => _EventType.cleanup,
          };
          return Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _CommunityCard(
              event: event,
              day: date.day.toString(),
              month: monthNames[date.month - 1],
              going: '${event.participantCount} ${s.t('going')}',
              type: type,
              joinLabel: s.t('join_short'),
              joinedLabel: s.t('leave_short'),
              fullLabel: s.t('event_full'),
              busy: _eventActionsInProgress.contains(event.id),
              onToggle: () => _toggleEventRegistration(event),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ----------------------------------------------------------------
  // TIPS
  // ----------------------------------------------------------------

  Widget _buildTips(AppStrings s) {
    return SizedBox(
      height: 200,
      child: FutureBuilder<List<ArticleMetadata>>(
        future: _articlesFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(
                  () => _articlesFuture = PilaraApi.instance.articles(),
                ),
                child: Text(
                  s.lang == 0
                      ? 'Artikel gagal dimuat. Coba lagi.'
                      : 'Articles failed to load. Retry.',
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final articles = snapshot.data!.take(4).toList();
          if (articles.isEmpty) {
            return Center(
              child: Text(
                s.lang == 0 ? 'Belum ada artikel.' : 'No articles available.',
              ),
            );
          }
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: _hPad),
            itemCount: articles.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final article = articles[index];
              return _ArticleCard(
                title: article.title,
                imageUrl: article.headerImage,
                category: article.category,
                duration: article.readTime,
              );
            },
          );
        },
      ),
    );
  }
}

// ==================================================================
// STATISTIK INLINE (kartu poin)
// ==================================================================

class _InlineStat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _InlineStat({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.white.withValues(alpha: 0.9)),
        const SizedBox(width: 5),
        Flexible(
          child: Text.rich(
            TextSpan(
              text: '$value ',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: AppColors.white,
              ),
              children: [
                TextSpan(
                  text: label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ==================================================================
// SHORTCUT / FITUR (ringkas, 4 x 2 dalam satu kartu)
// ==================================================================

class _ShortcutItem {
  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback? onTap;

  const _ShortcutItem(
    this.icon,
    this.label,
    this.bg,
    this.fg, {
    this.onTap,
  });
}

class _ShortcutGrid extends StatelessWidget {
  final int lang;
  final VoidCallback onAgendaReturned;
  const _ShortcutGrid({
    required this.lang,
    required this.onAgendaReturned,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(lang);

    final items = <_ShortcutItem>[
      _ShortcutItem(Icons.military_tech_rounded, s.t('level_badge'),
          AppColors.mint, AppColors.primaryGreen,
          onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PointsGuideScreen(),
                ),
              )),
      _ShortcutItem(Icons.stars_rounded, s.t('how_to_earn'), AppColors.mint,
          AppColors.primaryGreen,
          onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PointsGuideScreen(),
                ),
              )),
      _ShortcutItem(Icons.history_rounded, s.t('history'), AppColors.mint,
          AppColors.primaryGreen,
          onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const RiwayatScreen(),
                ),
              )),
      _ShortcutItem(Icons.calculate_rounded, s.t('impact_calc'), AppColors.mint,
          AppColors.primaryGreen,
          onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ImpactCalculatorScreen(),
                ),
              )),
      _ShortcutItem(Icons.emoji_events_rounded, s.t('challenge'),
          AppColors.mint, AppColors.primaryGreen,
          onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const WeeklyChallengeScreen(),
                ),
              )),
      _ShortcutItem(Icons.event_rounded, s.t('agenda'), AppColors.mint,
          AppColors.primaryGreen, onTap: () async {
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => const AgendaScreen(),
          ),
        );
        onAgendaReturned();
      }),
      _ShortcutItem(Icons.menu_book_rounded, s.t('guide'), AppColors.mint,
          AppColors.primaryGreen,
          onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const GuideScreen(),
                ),
              )),
      _ShortcutItem(
        Icons.local_shipping_rounded,
        s.t('deposit_shortcut'),
        AppColors.mint,
        AppColors.primaryGreen,
        onTap: () => Navigator.of(context).push<int>(
          MaterialPageRoute<int>(
            builder: (_) => const DepositScreen(),
          ),
        ),
      ),
    ];

    Widget row(List<_ShortcutItem> rowItems) => Row(
          children: [
            for (final item in rowItems)
              Expanded(child: _ShortcutCell(item: item)),
            if (rowItems.length < 4) const Expanded(child: SizedBox.shrink()),
          ],
        );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kBorderColor),
      ),
      child: Column(
        children: [
          row(items.sublist(0, 4)),
          const SizedBox(height: 10),
          row(items.sublist(4)),
        ],
      ),
    );
  }
}

class _ShortcutCell extends StatelessWidget {
  final _ShortcutItem item;
  const _ShortcutCell({required this.item});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: item.onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: item.bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(item.icon, color: item.fg, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              item.label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _kDarkText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================================================================
// SECTION HEADER
// ==================================================================

class _SectionHeader extends StatelessWidget {
  final String label;

  const _SectionHeader(this.label);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

// ==================================================================
// TANTANGAN MINGGUAN
// ==================================================================

class _ChallengeCard extends StatelessWidget {
  final AppStrings s;
  final WeeklyChallenge? challenge;
  final WeeklyChallengeParticipation? participation;
  final VoidCallback onTap;

  const _ChallengeCard({
    required this.s,
    required this.challenge,
    required this.participation,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isEnglish = s.lang == 1;
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _kBorderColor),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.emoji_events_outlined,
                color: AppColors.primaryGreen,
                size: 30,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.t('weekly_challenge'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: _kDarkText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _Chip(
                      icon: participation?.isCompleted == true
                          ? Icons.check_circle_outline
                          : Icons.info_outline_rounded,
                      label: challenge == null
                          ? (isEnglish
                              ? 'No published challenge'
                              : 'Belum ada tantangan')
                          : participation != null
                              ? (participation!.isCompleted
                                  ? (isEnglish ? 'Completed' : 'Selesai')
                                  : (isEnglish
                                      ? 'Progress ${participation!.progress}/${challenge!.target}'
                                      : 'Progres ${participation!.progress}/${challenge!.target}'))
                              : challenge!.title,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: _kMutedText),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _Chip({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.mint,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.primaryGreen),
          const SizedBox(width: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryGreen,
            ),
          ),
        ],
      ),
    );
  }
}

// ==================================================================
// KOMUNITAS (kartu event horizontal)
// ==================================================================

enum _EventType { cleanup, workshop, bank }

class _CommunityCard extends StatelessWidget {
  final CommunityEvent event;
  final String day;
  final String month;
  final String going;
  final _EventType type;
  final String joinLabel;
  final String joinedLabel;
  final String fullLabel;
  final bool busy;
  final VoidCallback onToggle;

  const _CommunityCard({
    required this.event,
    required this.day,
    required this.month,
    required this.going,
    required this.type,
    required this.joinLabel,
    required this.joinedLabel,
    required this.fullLabel,
    required this.busy,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final isJoined = event.isJoined;
    final canToggle = isJoined || event.registrationOpen;
    final actionLabel = busy
        ? '...'
        : isJoined
            ? joinedLabel
            : event.registrationOpen
                ? joinLabel
                : fullLabel;
    return Container(
      width: 260,
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _kBorderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _EventCover(type: type, imageUrl: event.coverImage),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          size: 11,
                          color: AppColors.primaryGreen,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$day $month',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: _kDarkText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  event.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.25,
                    fontWeight: FontWeight.w800,
                    color: _kDarkText,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      size: 13,
                      color: _kMutedText,
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        event.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: _kMutedText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        going,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _kDarkText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _AppButton(
                      label: actionLabel,
                      background: isJoined
                          ? AppColors.mint
                          : canToggle
                              ? AppColors.primaryGreen
                              : _kGreyBg,
                      foreground: isJoined
                          ? AppColors.primaryGreen
                          : canToggle
                              ? AppColors.white
                              : _kMutedText,
                      height: 32,
                      fontSize: 12,
                      radius: 10,
                      onTap: canToggle && !busy ? onToggle : () {},
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Cover event: foto penyelenggara bila ada, kalau tidak ilustrasi default
/// sesuai jenis acara (bersih-bersih, workshop, bank sampah).
class _EventCover extends StatelessWidget {
  final _EventType type;
  final String? imageUrl;

  const _EventCover({required this.type, this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final Color top;
    final Color bottom;
    final Color waveBack;
    final Color waveFront;
    final Color iconColor;
    final IconData icon;

    switch (type) {
      case _EventType.cleanup:
        top = const Color(0xFFBFEBF2);
        bottom = const Color(0xFFE8F8F4);
        waveBack = const Color(0xFF7DD3CC);
        waveFront = const Color(0xFF2FB1A6);
        iconColor = const Color(0xFF0E8A7B);
        icon = Icons.beach_access_rounded;
        break;
      case _EventType.workshop:
        top = const Color(0xFFFFF1C9);
        bottom = const Color(0xFFF3F9DF);
        waveBack = const Color(0xFFB5E09C);
        waveFront = const Color(0xFF6CBB6F);
        iconColor = const Color(0xFF2E8B57);
        icon = Icons.compost_rounded;
        break;
      case _EventType.bank:
        top = const Color(0xFFDCE8FF);
        bottom = const Color(0xFFEEF4FF);
        waveBack = const Color(0xFFABCBF6);
        waveFront = const Color(0xFF6BA3EA);
        iconColor = const Color(0xFF3B82F6);
        icon = Icons.recycling_rounded;
        break;
    }

    final illustration = Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _CoverPainter(
            top: top,
            bottom: bottom,
            waveBack: waveBack,
            waveFront: waveFront,
          ),
        ),
        Align(
          alignment: const Alignment(0.55, 0.05),
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.92),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: iconColor),
          ),
        ),
      ],
    );

    if (imageUrl == null || imageUrl!.isEmpty) return illustration;
    return Image.network(
      imageUrl!,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => illustration,
    );
  }
}

class _CoverPainter extends CustomPainter {
  final Color top;
  final Color bottom;
  final Color waveBack;
  final Color waveFront;

  const _CoverPainter({
    required this.top,
    required this.bottom,
    required this.waveBack,
    required this.waveFront,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(rect),
    );

    // matahari / awan lembut
    canvas.drawCircle(
      Offset(w * 0.18, h * 0.3),
      h * 0.16,
      Paint()..color = AppColors.white.withValues(alpha: 0.45),
    );

    final back = Path()
      ..moveTo(0, h * 0.62)
      ..quadraticBezierTo(w * 0.25, h * 0.46, w * 0.5, h * 0.62)
      ..quadraticBezierTo(w * 0.75, h * 0.78, w, h * 0.58)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(back, Paint()..color = waveBack);

    final front = Path()
      ..moveTo(0, h * 0.78)
      ..quadraticBezierTo(w * 0.3, h * 0.64, w * 0.55, h * 0.78)
      ..quadraticBezierTo(w * 0.8, h * 0.92, w, h * 0.74)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(front, Paint()..color = waveFront);
  }

  @override
  bool shouldRepaint(covariant _CoverPainter old) =>
      old.top != top ||
      old.bottom != bottom ||
      old.waveBack != waveBack ||
      old.waveFront != waveFront;
}

// ==================================================================
// KATEGORI SAMPAH (tile horizontal ringkas)
// ==================================================================

class _WasteItem {
  final String image;
  final String title;
  final String subtitle;
  final String detail;
  final IconData icon;
  final Color bg;
  final Color fg;

  const _WasteItem({
    required this.image,
    required this.title,
    required this.subtitle,
    required this.detail,
    required this.icon,
    required this.bg,
    required this.fg,
  });
}

class _WasteCategoryGrid extends StatelessWidget {
  final int lang;
  const _WasteCategoryGrid({required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(lang);

    final items = <_WasteItem>[
      _WasteItem(
        image: 'assets/images/organik.jpg',
        title: s.t('waste_organic'),
        subtitle: s.t('waste_organic_sub'),
        detail: lang == 0
            ? 'Sampah organik berasal dari sisa makanan, kulit buah dan sayur, daun, ranting, serta bahan alami lain yang dapat terurai. Pisahkan dari plastik atau limbah berbahaya, lalu gunakan untuk kompos, eco-enzyme, atau pengolahan maggot jika tersedia. Sampah organik basah sebaiknya dibungkus dengan bahan yang dapat terurai dan dibawa ke fasilitas pengelolaan terdekat.'
            : 'Organic waste comes from food scraps, fruit and vegetable peels, leaves, twigs, and other natural materials that can decompose. Keep it separate from plastic or hazardous waste, then use it for compost, eco-enzyme, or maggot processing when available. Store wet organic waste in a suitable container and take it to a nearby local facility.',
        icon: Icons.eco_rounded,
        bg: AppColors.mint,
        fg: AppColors.primaryGreen,
      ),
      _WasteItem(
        image: 'assets/images/anorganik.jpg',
        title: s.t('waste_inorganic'),
        subtitle: s.t('waste_inorganic_sub'),
        detail: lang == 0
            ? 'Sampah anorganik meliputi plastik, kertas, kaca, kaleng, karton, dan logam yang dapat dipilah kembali. Bilas wadah bekas, lepaskan sisa makanan, keringkan, lalu kumpulkan menurut jenisnya untuk dijual atau disetor ke bank sampah. Hindari memasukkan kaca pecah, beling tajam, atau kemasan yang tercampur limbah berbahaya ke tempat daur ulang biasa.'
            : 'Inorganic waste includes plastic, paper, glass, cans, cardboard, and metal that can be sorted again. Rinse containers, remove food residue, dry them, and separate items by type before sending them to a waste bank or recycler. Do not place broken glass, sharp objects, or packaging contaminated with hazardous waste in normal recycling bins.',
        icon: Icons.recycling_rounded,
        bg: _kBlueBg,
        fg: _kBlueFg,
      ),
      _WasteItem(
        image: 'assets/images/sampah_b3.jpg',
        title: s.t('waste_b3'),
        subtitle: s.t('waste_b3_sub'),
        detail: lang == 0
            ? 'B3 adalah limbah dengan sifat berbahaya atau spesial, termasuk baterai bekas, lampu fluoresen, pestisida, cat, alat medis tajam, dan obat kedaluwarsa. Jangan dibakar, dibuang ke tanah atau saluran air, atau dibuang bersama sampah rumah tangga biasa. Simpan dalam wadah terpisah yang aman dan serahkan ke fasilitas pengelolaan B3 atau layanan pengambilan resmi.'
            : 'Hazardous waste includes batteries, fluorescent lamps, pesticides, paint, sharps, and expired medicine. Do not burn it or dispose of it in soil, drains, or regular household bins. Store it separately in a safe container and take it to an authorized hazardous-waste facility or collection service.',
        icon: Icons.warning_amber_rounded,
        bg: _kRoseBg,
        fg: _kRoseFg,
      ),
      _WasteItem(
        image: 'assets/images/sampah_lainnya.jpg',
        title: s.t('waste_other'),
        subtitle: s.t('waste_other_sub'),
        detail: lang == 0
            ? 'Kategori residu mencakup benda yang sulit dikomposkan atau didaur ulang, misalnya popok bekas, tisu kotor, styrofoam tercampur, dan produk sekali pakai yang terkontaminasi. Kosongkan isi berpotensi berbahaya jika aman, bungkus rapat, lalu ikuti aturan pengelolaan sampah kota setempat. Kurangi pemakaian sekali pakai dan pilih produk yang dapat digunakan kembali.'
            : 'Residual waste includes items that are difficult to compost or recycle, such as used diapers, dirty tissues, contaminated foam packaging, and disposable products. Empty any safe residues, wrap the waste securely, and follow local municipal waste rules. Reduce disposable products and choose reusable alternatives when possible.',
        icon: Icons.delete_outline_rounded,
        bg: _kGreyBg,
        fg: _kMutedText,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        mainAxisExtent: 72,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) => _WasteCategory(item: items[index]),
    );
  }
}

class _WasteCategory extends StatelessWidget {
  final _WasteItem item;

  const _WasteCategory({required this.item});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _kBorderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: Colors.transparent,
          builder: (_) => _WasteCategoryDetail(item: item),
        ),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: Image.asset(
                    item.image,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: item.bg,
                      alignment: Alignment.center,
                      child: Icon(item.icon, color: item.fg, size: 26),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: _kDarkText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        height: 1.2,
                        color: _kMutedText,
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
}

class _WasteCategoryDetail extends StatelessWidget {
  final _WasteItem item;

  const _WasteCategoryDetail({required this.item});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      minChildSize: 0.35,
      maxChildSize: 0.85,
      expand: false,
      builder: (context, scrollController) => Container(
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: _kBorderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: item.bg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(item.icon, color: item.fg, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: _kDarkText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.subtitle,
                        style: const TextStyle(
                          fontSize: 13,
                          color: _kMutedText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              item.detail,
              style: const TextStyle(
                fontSize: 14,
                height: 1.55,
                color: _kDarkText,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              style: FilledButton.styleFrom(
                backgroundColor: item.fg,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================================================================
// BANNER CTA BAWAH
// ==================================================================

class _BottomBanner extends StatelessWidget {
  final int lang;
  final VoidCallback onTap;

  const _BottomBanner({required this.lang, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(lang);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryGreen,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.t('banner_title'),
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  s.t('banner_desc'),
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.white.withValues(alpha: 0.85),
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _AppButton(
            label: s.t('banner_btn'),
            icon: Icons.center_focus_strong_rounded,
            background: AppColors.white,
            foreground: AppColors.primaryGreen,
            height: 42,
            fontSize: 13,
            onTap: onTap,
          ),
        ],
      ),
    );
  }
}

class _ArticleCard extends StatelessWidget {
  final String title;
  final String imageUrl;
  final String category;
  final String duration;

  const _ArticleCard({
    required this.title,
    required this.imageUrl,
    required this.category,
    required this.duration,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, AppRouter.articles),
      child: SizedBox(
        width: 220,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return Container(color: AppColors.mint);
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: AppColors.mint,
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.image_not_supported_rounded,
                              color: AppColors.primaryGreen,
                              size: 36,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.center,
                          colors: [
                            Colors.black.withValues(alpha: 0.6),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.white.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            category == 'Makanan' || category == 'Food'
                                ? Icons.restaurant_rounded
                                : Icons.home_rounded,
                            size: 13,
                            color: AppColors.primaryGreen,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$category • $duration',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: _kDarkText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 40, // Tinggi tetap agar seragam (2 baris max)
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  height: 1.3,
                  color: _kDarkText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// NOTIFICATION SHEET
// ==================================================================

class _NotificationSheet extends StatefulWidget {
  final AppStrings s;
  final List<AgendaItem> notifications;
  final bool notificationsEnabled;
  final String? error;
  final Future<List<AgendaItem>> Function() loadNotifications;

  const _NotificationSheet({
    required this.s,
    required this.notifications,
    required this.notificationsEnabled,
    required this.error,
    required this.loadNotifications,
  });

  @override
  State<_NotificationSheet> createState() => _NotificationSheetState();
}

class _NotificationSheetState extends State<_NotificationSheet> {
  late List<AgendaItem> _notifications;
  String? _error;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _notifications = widget.notifications;
    _error = widget.error;
  }

  Future<void> _retry() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final notifications = await widget.loadNotifications();
      if (!mounted) return;
      setState(() => _notifications = notifications);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _notifications = [];
        _error = error.toString();
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.s;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Icon(Icons.notifications_rounded,
                  color: AppColors.primaryGreen),
              const SizedBox(width: 10),
              Text(
                strings.t('notif_title'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _kDarkText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            _emptyNotificationCard(
              icon: Icons.error_outline,
              title: strings.t('notif_error'),
              description: _error!,
              action: TextButton(
                onPressed: _retry,
                child: Text(strings.t('notif_retry')),
              ),
            )
          else if (!widget.notificationsEnabled)
            _emptyNotificationCard(
              icon: Icons.notifications_off_outlined,
              title: strings.t('notif_disabled'),
              description: strings.t('notif_disabled_desc'),
            )
          else if (_notifications.isEmpty)
            _emptyNotificationCard(
              icon: Icons.notifications_none_rounded,
              title: strings.t('notif_empty'),
              description: strings.t('notif_desc'),
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.55,
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _notifications.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final item = _notifications[index];
                  final time = MaterialLocalizations.of(context)
                      .formatTimeOfDay(TimeOfDay.fromDateTime(item.startsAt));
                  final date =
                      MaterialLocalizations.of(context).formatMediumDate(
                    item.startsAt,
                  );
                  final reminder = item.reminderMinutesBefore!;
                  final reminderLabel = reminder == 0
                      ? strings.t('notif_at_start')
                      : '$reminder ${strings.t('notif_minutes_before')}';
                  return ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.mint,
                      child: Icon(
                        Icons.event_note_outlined,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                    title: Text(item.title),
                    subtitle: Text(
                      '$date • $time\n'
                      '${strings.t('notif_reminder')}: $reminderLabel',
                    ),
                    isThreeLine: true,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _emptyNotificationCard({
    required IconData icon,
    required String title,
    required String description,
    Widget? action,
  }) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.mint,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          children: [
            Icon(icon, size: 42, color: AppColors.primaryGreen),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _kDarkText,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _kMutedText, fontSize: 13),
            ),
            if (action != null) ...[
              const SizedBox(height: 8),
              action,
            ],
          ],
        ),
      );
}
