import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppTheme {
  static ThemeData get lightTheme {
    final scheme = ColorScheme.fromSeed(
      brightness: Brightness.light,
        seedColor: AppColors.primaryGreen,
        primary: AppColors.primaryGreen,
        secondary: AppColors.softGreen,
      ).copyWith(
        surface: AppColors.white,
        onSurface: AppColors.darkText,
        onSurfaceVariant: AppColors.mutedText,
      );
    return _buildTheme(scheme, AppColors.background);
  }

  static ThemeData get darkTheme {
    final scheme = ColorScheme.fromSeed(
      brightness: Brightness.dark,
      seedColor: AppColors.primaryGreen,
      primary: const Color(0xFF91D5A9),
      secondary: const Color(0xFF85C99A),
      surface: const Color(0xFF19221D),
    ).copyWith(
      onSurface: const Color(0xFFE6EEE8),
      onSurfaceVariant: const Color(0xFFB5C2B9),
      outline: const Color(0xFF64736A),
      outlineVariant: const Color(0xFF3B4940),
    );
    return _buildTheme(scheme, const Color(0xFF111813));
  }

  static ThemeData _buildTheme(ColorScheme scheme, Color background) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 16,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
      ),
    );
  }
}