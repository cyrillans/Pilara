import 'package:flutter/material.dart';

import '../data/dummy_articles.dart';

import '../screens/splash_screen.dart';
import '../screens/signin_screen.dart';
import '../screens/home_screen.dart';
import '../screens/camera_screen.dart';
import '../screens/pilah_screen.dart';
import '../screens/belajar_screen.dart';
import '../screens/dictionary_screen.dart';
import '../screens/community_screen.dart';
import '../screens/riwayat_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/detail_screen.dart';
import '../screens/articles_screen.dart';
import '../screens/article_detail_screen.dart';

class AppRouter {
  static const String splash = '/';
  static const String signin = '/signin';
  static const String signup = '/signup';
  static const String home = '/home';
  static const String camera = '/camera';
  static const String pilah = '/pilah';
  static const String belajar = '/belajar';
  static const String tutorialDetail = '/tutorial-detail';
  static const String dictionary = '/dictionary';
  static const String community = '/community';
  static const String riwayat = '/riwayat';
  static const String profile = '/profile';
  static const String detail = '/detail';
  static const String articles = '/articles';
  static const String articleDetail = '/article-detail';

  static MaterialPageRoute<dynamic> _page(
    RouteSettings settings,
    Widget Function() builder,
  ) {
    return MaterialPageRoute(
      settings: settings,
      builder: (_) => builder(),
    );
  }

  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case splash:
        return _page(settings, () => const SplashScreen());

      case signin:
        return _page(settings, () => const SignInScreen());

      case signup:
        return _page(settings, () => const CompleteProfileScreen());

      case home:
        return _page(settings, () => const HomeScreen());

      case camera:
        return _page(settings, () => const CameraScreen());

      case pilah:
        return _page(settings, () => const PilahScreen());

      case belajar:
        return _page(settings, () => const LearnScreen());

      case tutorialDetail:
        final tutorial = settings.arguments;
        if (tutorial is! Tutorial) {
          return _page(settings, () => const LearnScreen());
        }
        return _page(
          settings,
          () => TutorialDetailScreen(tutorial: tutorial),
        );

      case dictionary:
        return _page(settings, () => const DictionaryScreen());

      case community:
        return _page(settings, () => const CommunityScreen());

      case riwayat:
        return _page(settings, () => const RiwayatScreen());

      case profile:
        return _page(settings, () => const ProfileScreen());

      case detail:
        return _page(settings, () => const DetailScreen());

      case articles:
        return _page(settings, () => const ArticlesScreen());

      case articleDetail:
        final article = settings.arguments;
        if (article is! Article) {
          return _page(settings, () => const ArticlesScreen());
        }
        return _page(
          settings,
          () => ArticleDetailScreen(article: article),
        );

      default:
        return _page(settings, () => const SplashScreen());
    }
  }
}
