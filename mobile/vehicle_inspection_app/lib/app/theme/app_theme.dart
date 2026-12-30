import 'package:flutter/material.dart';

/// Institutional EMAPA color palette tokens.
class AppColors {
  AppColors._();

  /// Deep institutional blue (primary actions and headers).
  static const Color primaryDeep = Color(0xFF143A6B);

  /// Darker navy tone for splash and welcome header background.
  static const Color headerDark = Color(0xFF0D274A);

  /// Secondary institutional blue.
  static const Color secondaryBlue = Color(0xFF1F5692);

  /// Water-blue accent inspired by EMAPA identity (used sparingly).
  static const Color waterAccent = Color(0xFF1CA3D8);

  /// Subtle cool-gray canvas background.
  static const Color canvas = Color(0xFFF4F7FA);

  /// Clean white card and form surface.
  static const Color surface = Color(0xFFFFFFFF);

  /// Subtle neutral border.
  static const Color border = Color(0xFFD8E1EB);

  /// Primary text (near-black, never pure #000).
  static const Color textPrimary = Color(0xFF102033);

  /// Secondary text with WCAG AA contrast on light surfaces.
  static const Color textSecondary = Color(0xFF4A5D73);

  /// Subtle light text on dark institutional headers.
  static const Color headerSubtitle = Color(0xFFCBD5E1);

  /// Semantic status colors.
  static const Color infoBg = Color(0xFFEAF4FA);
  static const Color online = Color(0xFF157347);
  static const Color onlineBg = Color(0xFFECFDF5);
  static const Color offline = Color(0xFF9A5B00);
  static const Color offlineBg = Color(0xFFFFF7ED);
  static const Color offlineBorder = Color(0xFFFDBA74);
  static const Color danger = Color(0xFFC62828);
  static const Color dangerBg = Color(0xFFFEF2F2);
  static const Color dangerBorder = Color(0xFFFECACA);
}

class AppTheme {
  AppTheme._();

  static ThemeData get light {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primaryDeep,
      brightness: Brightness.light,
      primary: AppColors.primaryDeep,
      onPrimary: Colors.white,
      secondary: AppColors.secondaryBlue,
      onSecondary: Colors.white,
      tertiary: AppColors.waterAccent,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      error: AppColors.danger,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.canvas,
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        backgroundColor: AppColors.primaryDeep,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primaryDeep, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger, width: 2),
        ),
        hintStyle: const TextStyle(color: Color(0xFF7B8CA0)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryDeep,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 52),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 52),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
