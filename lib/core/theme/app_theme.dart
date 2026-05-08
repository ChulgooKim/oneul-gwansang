import 'package:flutter/material.dart';

class AppTheme {
  static const _gold = Color(0xFFD4AF37);
  static const _purple = Color(0xFF6B46C1);
  static const _bg = Color(0xFF0F0B1A);

  static ThemeData get dark => ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _bg,
        colorScheme: const ColorScheme.dark(
          primary: _gold,
          secondary: _purple,
          surface: Color(0xFF1A1424),
        ),
        useMaterial3: true,
      );
}
