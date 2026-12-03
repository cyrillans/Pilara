import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import 'home_screen.dart';

const Color _ink = Color(0xFF1F2A24);
const Color _muted = Color(0xFF6B7A72);

// ==================================================================
// KOMUNITAS (tab navbar)
// ==================================================================

class CommunityScreen extends StatelessWidget {
  const CommunityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: appLanguage,
      builder: (context, lang, _) {
        final s = AppStrings(lang);
        final events = buildCommunityEvents(s, width: double.infinity);

        return Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            bottom: false,
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
              children: [
                Text(
                  s.t('community_title'),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  lang == 0
                      ? 'Gabung aksi dan event pilah sampah di sekitarmu.'
                      : 'Join waste-sorting actions and events near you.',
                  style: const TextStyle(fontSize: 13, color: _muted),
                ),
                const SizedBox(height: 20),
                for (final event in events) ...[
                  SizedBox(height: 226, child: event),
                  const SizedBox(height: 14),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
