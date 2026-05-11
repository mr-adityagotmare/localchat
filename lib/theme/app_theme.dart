// lib/theme/app_theme.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppTheme {
  // ─── Color Palette ────────────────────────────────────────────────────────
  static const bg = Color(0xFF0A0F14);
  static const surface = Color(0xFF111820);
  static const surfaceElevated = Color(0xFF1A2332);
  static const surfaceHigh = Color(0xFF222D3D);
  static const border = Color(0xFF1E2D3D);
  static const borderBright = Color(0xFF2A3F54);

  static const accent = Color(0xFF00D9A6);
  static const accentDim = Color(0xFF009B77);
  static const accentGlow = Color(0x2200D9A6);

  static const msgOut = Color(0xFF0D3D2E);
  static const msgIn = Color(0xFF1A2332);

  static const textPrimary = Color(0xFFE8F0FE);
  static const textSecondary = Color(0xFF8899AA);
  static const textMuted = Color(0xFF4A5568);

  static const online = Color(0xFF00D9A6);
  static const offline = Color(0xFF4A5568);
  static const unread = Color(0xFF00D9A6);

  static const sentColor = Color(0xFF8899AA);
  static const deliveredColor = Color(0xFF8899AA);
  static const readColor = Color(0xFF00D9A6);

  // ─── Theme ────────────────────────────────────────────────────────────────
  static ThemeData get theme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        surface: surface,
        primary: accent,
        secondary: accentDim,
        onPrimary: Colors.black,
        onSurface: textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: textPrimary,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarBrightness: Brightness.dark,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarColor: bg,
        ),
      ),
      dividerColor: border,
      dividerTheme: const DividerThemeData(color: border, space: 0),
    );
  }
}