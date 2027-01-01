import 'package:flutter/material.dart';

/// ডেলিভারি হিসাবের নিজস্ব ডিজাইন: গাঢ় নীল-বেগুনি (indigo) + অ্যাম্বার।
/// পকেটখাতার সবুজ-ক্রিম থেকে সম্পূর্ণ আলাদা।
abstract final class AppColors {
  static const primary = Color(0xFF3730A3); // গাঢ় ইন্ডিগো
  static const primaryLight = Color(0xFF6366F1);
  static const accent = Color(0xFFF59E0B); // অ্যাম্বার
  static const income = Color(0xFF15803D);
  static const expense = Color(0xFFDC2626);
  static const warning = Color(0xFFD97706);
  static const lightBg = Color(0xFFF5F5FA);
  static const darkBg = Color(0xFF12121E);
}

ThemeData buildTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: brightness,
    primary: isDark ? AppColors.primaryLight : AppColors.primary,
    secondary: AppColors.accent,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
    // Hind Siliguri ফন্ট ফাইল যোগ হলে এখানে fontFamily বসবে;
    // ততদিন সিস্টেম ফন্টে বাংলা দেখাবে (assets/fonts/README.md)।
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      filled: true,
    ),
    navigationBarTheme: NavigationBarThemeData(
      indicatorColor: AppColors.accent.withValues(alpha: 0.35),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.accent,
      foregroundColor: Color(0xFF1F2937),
    ),
  );
}
