import 'package:flutter/material.dart';
import 'wastewise_colors.dart';

class WasteWiseSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;

  static const double radiusSm = 12;
  static const double radiusMd = 18;
  static const double radiusLg = 24;
  static const double radiusPill = 999;
}

class WasteWiseTheme {
  static ThemeData get darkBotanicalTheme {
    const colorScheme = ColorScheme.dark(
      primary: WasteWiseColors.richEmerald,
      onPrimary: WasteWiseColors.midnightForest,
      secondary: WasteWiseColors.deepBotanical,
      onSecondary: WasteWiseColors.naturalIvory,
      surface: WasteWiseColors.forestSurface,
      onSurface: WasteWiseColors.naturalIvory,
      surfaceContainerHighest: WasteWiseColors.forestCard,
      error: WasteWiseColors.errorMuted,
      onError: WasteWiseColors.naturalIvory,
      outline: WasteWiseColors.forestBorder,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: WasteWiseColors.midnightForest,
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: WasteWiseColors.naturalIvory,
        titleTextStyle: TextStyle(
          color: WasteWiseColors.naturalIvory,
          fontSize: 19,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
      ),
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w700,
          color: WasteWiseColors.naturalIvory,
          height: 1.15,
          letterSpacing: -0.6,
        ),
        headlineMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          color: WasteWiseColors.naturalIvory,
          height: 1.2,
          letterSpacing: -0.4,
        ),
        headlineSmall: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          color: WasteWiseColors.naturalIvory,
          letterSpacing: -0.3,
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: WasteWiseColors.naturalIvory,
        ),
        titleMedium: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: WasteWiseColors.naturalIvory,
        ),
        bodyLarge: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: WasteWiseColors.naturalIvory,
          height: 1.45,
        ),
        bodyMedium: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
          color: WasteWiseColors.sageGreen,
          height: 1.4,
        ),
        labelLarge: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: WasteWiseColors.midnightForest,
        ),
        labelMedium: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: WasteWiseColors.sageGreen,
        ),
      ),
      cardTheme: CardThemeData(
        color: WasteWiseColors.forestCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(WasteWiseSpacing.radiusMd),
          side: const BorderSide(color: WasteWiseColors.forestBorder, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: WasteWiseColors.forestInputFill,
        hintStyle: const TextStyle(color: WasteWiseColors.textMuted, fontSize: 14),
        labelStyle: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: WasteWiseColors.forestBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: WasteWiseColors.forestBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: WasteWiseColors.leafBright, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: WasteWiseColors.errorMuted),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: WasteWiseColors.forestBorder,
        thickness: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: WasteWiseColors.forestCardElevated,
        contentTextStyle: const TextStyle(color: WasteWiseColors.naturalIvory),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  static ThemeData get lightIvoryTheme {
    const colorScheme = ColorScheme.light(
      primary: WasteWiseColors.richEmerald,
      onPrimary: WasteWiseColors.naturalIvory,
      secondary: WasteWiseColors.deepBotanical,
      onSecondary: WasteWiseColors.naturalIvory,
      surface: WasteWiseColors.naturalIvory,
      onSurface: WasteWiseColors.charcoal,
      outline: WasteWiseColors.sageGreen,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: WasteWiseColors.naturalIvory,
    );
  }
}
