import 'package:flutter/material.dart';

class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isEnglish = Localizations.localeOf(context).languageCode == 'en';
    final sections = isEnglish
        ? const [
            (
              Icons.camera_alt_outlined,
              'Sort waste',
              'Open Scan from the home screen and point the camera at one item. Review the suggested category before disposing of it.',
            ),
            (
              Icons.chat_bubble_outline_rounded,
              'Ask Pilara Bot',
              'Ask questions about waste, recycling, or environmental habits from the home screen or while reading a learning material.',
            ),
            (
              Icons.menu_book_outlined,
              'Learn',
              'Browse the learning materials and save your progress as you complete steps.',
            ),
            (
              Icons.history_rounded,
              'History',
              'Review your recorded sorting activities by month. A scan is not a verified deposit and currently does not award points.',
            ),
            (
              Icons.event_outlined,
              'Agenda',
              'Add a personal schedule, choose a date and time, and optionally set a reminder. Schedules sync with your account; notifications are stored on this device.',
            ),
            (
              Icons.calculate_outlined,
              'Calculator',
              'Estimate avoided CO₂e for selected materials or use the basic arithmetic calculator. Impact values are educational estimates, not local measurements.',
            ),
            (
              Icons.emoji_events_outlined,
              'Weekly challenge',
              'This section will show an active weekly challenge when one is published. If no challenge is available, the screen will say so rather than showing sample data.',
            ),
          ]
        : const [
            (
              Icons.camera_alt_outlined,
              'Pilah sampah',
              'Buka Scan dari beranda dan arahkan kamera ke satu benda. Periksa kembali kategori saran sebelum membuangnya.',
            ),
            (
              Icons.chat_bubble_outline_rounded,
              'Tanya Pilara Bot',
              'Tanyakan hal tentang sampah, daur ulang, atau kebiasaan ramah lingkungan dari beranda maupun saat membaca materi belajar.',
            ),
            (
              Icons.menu_book_outlined,
              'Belajar',
              'Jelajahi materi belajar dan simpan progres saat menyelesaikan langkah-langkahnya.',
            ),
            (
              Icons.history_rounded,
              'Riwayat',
              'Tinjau aktivitas pemilahan yang tercatat per bulan. Hasil scan bukan setoran terverifikasi dan saat ini belum memberi poin.',
            ),
            (
              Icons.event_outlined,
              'Agenda',
              'Tambahkan jadwal pribadi, pilih tanggal dan waktu, lalu atur pengingat bila perlu. Jadwal tersinkron ke akun; notifikasi tersimpan di perangkat ini.',
            ),
            (
              Icons.calculate_outlined,
              'Kalkulator',
              'Perkirakan CO₂e yang dihindari untuk material tertentu atau gunakan kalkulator hitung biasa. Nilai dampak adalah estimasi edukatif, bukan pengukuran lokal.',
            ),
            (
              Icons.emoji_events_outlined,
              'Tantangan mingguan',
              'Bagian ini menampilkan tantangan mingguan yang aktif jika sudah diterbitkan. Jika belum tersedia, aplikasi akan menampilkan status kosong tanpa data contoh.',
            ),
          ];

    return Scaffold(
      appBar: AppBar(
        title: Text(isEnglish ? 'How to use Pilara' : 'Panduan Pilara'),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: sections.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final section = sections[index];
          return Card(
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              leading: Icon(section.$1,
                  color: Theme.of(context).colorScheme.primary),
              title: Text(
                section.$2,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(section.$3),
              ),
            ),
          );
        },
      ),
    );
  }
}
