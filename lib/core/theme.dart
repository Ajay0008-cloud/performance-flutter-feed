import 'package:flutter/material.dart';

/// Design system tokens for a premium, high-contrast dark visual interface.
class AppColors {
  static const Color background = Color(0xFF0F0E17);
  static const Color cardBg = Color(0xFF1E1C2A);
  static const Color primary = Color(0xFFFF2E93); // Vibrant Pink / Rose
  static const Color secondary = Color(0xFF2E8BFF); // Electric Blue
  static const Color textPrimary = Color(0xFFFFFFFE);
  static const Color textSecondary = Color(0xFFA7A9BE);
  static const Color border = Color(0xFF2E2C3D);
  static const Color shadow = Color(0x7F000000);
}

class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData.dark(useMaterial3: true).copyWith(
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primary,
        secondary: AppColors.secondary,
        surface: AppColors.cardBg,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
          letterSpacing: 1.0,
        ),
      ),
      cardTheme: const CardThemeData(
        color: AppColors.cardBg,
        elevation: 0,
        margin: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      textTheme: const TextTheme(
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  /// Large blur radius BoxShadow representing the visually rich post card style.
  /// This triggers high rasterization overhead on scroll, validating the usage
  /// of RepaintBoundary wrapper.
  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: AppColors.shadow.withAlpha((0.45 * 255).round()),
          blurRadius: 24,
          spreadRadius: -4,
          offset: const Offset(0, 16),
        ),
        BoxShadow(
          color: AppColors.primary.withAlpha((0.08 * 255).round()),
          blurRadius: 32,
          spreadRadius: -8,
          offset: const Offset(0, -4),
        ),
      ];

}
