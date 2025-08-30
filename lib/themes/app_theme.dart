import 'package:flutter/material.dart';

class AppTheme {
  // Light theme colors
  static const Color primaryLight = Color(0xFF4CAF50);
  static const Color secondaryLight = Color(0xFF66BB6A);
  static const Color backgroundLight = Color(0xFFF5F5F5);
  static const Color cardLight = Color(0xFFFFFFFF);

  // Dark theme colors
  static const Color primaryDark = Color(0xFF43A047);
  static const Color secondaryDark = Color(0xFF4CAF50);
  static const Color backgroundDark = Color(0xFF121212);
  static const Color cardDark = Color(0xFF1E1E1E);

  // Light theme
  static ThemeData get lightTheme {
    // Start with the light theme
    final baseTheme = ThemeData.light(useMaterial3: true);

    // Create color scheme
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryLight,
      brightness: Brightness.light,
    );

    // Return the modified theme
    return baseTheme.copyWith(
      colorScheme: colorScheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: cardLight,
        foregroundColor: Colors.black87,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 2,
      ),
      // Set individual card properties instead of using cardTheme directly
      cardColor: cardLight,
      // Note: We're not setting cardTheme directly to avoid the type issue
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: primaryLight,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
      ),
      scaffoldBackgroundColor: backgroundLight,
    );
  }

  // Dark theme
  static ThemeData get darkTheme {
    // Start with the dark theme
    final baseTheme = ThemeData.dark(useMaterial3: true);

    // Create color scheme
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryDark,
      brightness: Brightness.dark,
    );

    // Return the modified theme
    return baseTheme.copyWith(
      colorScheme: colorScheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: cardDark,
        centerTitle: false,
        elevation: 0,
      ),
      // Set individual card properties instead of using cardTheme directly
      cardColor: cardDark,
      // Note: We're not setting cardTheme directly to avoid the type issue
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: primaryDark,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        ),
      ),
      scaffoldBackgroundColor: backgroundDark,
    );
  }
}