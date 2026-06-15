import 'package:flutter/material.dart';

class AppTheme {
  static const _accentBlue = Color(0xFF1473E6);

  static ThemeData light() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _accentBlue,
        brightness: Brightness.light,
        surface: const Color(0xFFF5F5F5),
      ),
      scaffoldBackgroundColor: const Color(0xFFE8E8E8),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF323232),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      dividerColor: const Color(0xFFBDBDBD),
      fontFamily: 'Segoe UI',
    );
  }

  static ThemeData dark() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _accentBlue,
        brightness: Brightness.dark,
        surface: const Color(0xFF2B2B2B),
      ),
      scaffoldBackgroundColor: const Color(0xFF1E1E1E),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF1A1A1A),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      dividerColor: const Color(0xFF404040),
      fontFamily: 'Segoe UI',
    );
  }
}
