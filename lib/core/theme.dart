import 'package:flutter/material.dart';

/// AURACUT design tokens.
class AuraColors {
  static const background = Color(0xFF080808);
  static const surface = Color(0xFF141414);
  static const surfaceHigh = Color(0xFF1E1E1E);
  static const border = Color(0xFF2A2A2A);
  static const accent = Color(0xFFFF2020);
  static const textPrimary = Colors.white;
  static const textSecondary = Color(0xFFB4B4B4);
}

ThemeData buildAuraTheme() {
  const scheme = ColorScheme.dark(
    primary: AuraColors.accent,
    onPrimary: Colors.white,
    secondary: AuraColors.accent,
    surface: AuraColors.surface,
    onSurface: AuraColors.textPrimary,
    error: Color(0xFFFF5252),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AuraColors.background,
    canvasColor: AuraColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AuraColors.background,
      foregroundColor: AuraColors.textPrimary,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: AuraColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AuraColors.border),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AuraColors.surfaceHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AuraColors.surfaceHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AuraColors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AuraColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AuraColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AuraColors.accent),
      ),
    ),
    textTheme: const TextTheme(
      headlineSmall: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5),
      titleMedium: TextStyle(fontWeight: FontWeight.w700),
      bodyMedium: TextStyle(color: AuraColors.textSecondary),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AuraColors.surfaceHigh,
      contentTextStyle: const TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
