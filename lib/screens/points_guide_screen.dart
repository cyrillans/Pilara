import 'package:flutter/material.dart';

class PointsGuideScreen extends StatelessWidget {
  const PointsGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isEnglish = Localizations.localeOf(context).languageCode == 'en';
    final theme = Theme.of(context);
    final rules = isEnglish
        ? const [
            _PointRule(
              Icons.camera_alt_outlined,
              'AI scan',
              'Each successful new waste scan earns 1 point. Older scans are not counted retroactively.',
              '+1',
            ),
            _PointRule(
              Icons.menu_book_outlined,
              'Learning material',
              'Earn points once after completing every step in a material.',
              '+10',
            ),
            _PointRule(
              Icons.local_shipping_outlined,
              'Waste deposit',
              'Each self-reported deposit earns 10 points once, even when it contains multiple materials.',
              '+10',
            ),
            _PointRule(
              Icons.emoji_events_outlined,
              'Weekly challenge',
              'Earn points after completion is verified. Challenge verification is not active yet.',
              '+25',
            ),
          ]
        : const [
            _PointRule(
              Icons.camera_alt_outlined,
              'Scan AI',
              'Setiap scan sampah baru yang berhasil memberi 1 poin. Scan lama tidak dihitung ulang.',
              '+1',
            ),
            _PointRule(
              Icons.menu_book_outlined,
              'Materi belajar',
              'Poin diberikan sekali setelah semua langkah dalam satu materi selesai.',
              '+10',
            ),
            _PointRule(
              Icons.local_shipping_outlined,
              'Setoran sampah',
              'Satu catatan setoran mandiri memberi 10 poin, meskipun berisi beberapa jenis material.',
              '+10',
            ),
            _PointRule(
              Icons.emoji_events_outlined,
              'Tantangan mingguan',
              'Poin diberikan setelah penyelesaian terverifikasi. Verifikasi tantangan belum aktif.',
              '+25',
            ),
          ];
    final levelDescription = isEnglish
        ? 'Level 1 starts at 100 points. Each next level needs 100 more: Level 2 at 200, Level 3 at 300, Level 4 at 400, and so on without a cap.'
        : 'Level 1 dimulai pada 100 poin. Setiap level berikutnya membutuhkan 100 poin lagi: Level 2 pada 200, Level 3 pada 300, Level 4 pada 400, dan seterusnya tanpa batas.';
    final statusNote = isEnglish
        ? 'A deposit streak counts consecutive local calendar days with at least one deposit. Points from actions before this update are unchanged.'
        : 'Streak setoran menghitung hari kalender lokal berurutan yang memiliki setidaknya satu setoran. Poin dari aktivitas sebelum pembaruan ini tidak berubah.';

    return Scaffold(
      appBar: AppBar(
        title: Text(isEnglish ? 'Points and levels' : 'Cara Poin & Level'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final rule in rules)
            Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                leading: Icon(
                  rule.icon,
                  color: theme.colorScheme.primary,
                ),
                title: Text(
                  rule.title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(rule.description),
                ),
                trailing: Text(
                  rule.points,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEnglish ? 'Level progression' : 'Kenaikan level',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(levelDescription),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 20),
            child: Text(
              statusNote,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _PointRule {
  const _PointRule(this.icon, this.title, this.description, this.points);

  final IconData icon;
  final String title;
  final String description;
  final String points;
}
