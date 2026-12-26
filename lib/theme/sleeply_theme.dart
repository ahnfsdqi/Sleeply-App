import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class SleeplyColors {
  SleeplyColors._();

  static const Color cream = Color(0xFFF6F4EC);
  static const Color outer = Color(0xFFEAE7DC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF18181B);
  static const Color shadowInk = Color(0xFF1E293B);
  static const Color muted = Color(0xFF525866);
  static const Color hairline = Color(0xFFE4E7EC);

  static const Color primary = Color(0xFFFF7043);
  static const Color primaryHover = Color(0xFFF05A2B);
  static const Color accentYellow = Color(0xFFFFC815);
  static const Color accentYellowHover = Color(0xFFF2B800);
  static const Color accentBlue = Color(0xFF3CB4E7);
  static const Color accentPurple = Color(0xFF7C6AE6);
  static const Color deepPurple = Color(0xFF5B48C4);

  static const Color catGreen = Color(0xFF22C55E);
  static const Color catMint = Color(0xFF4ADE80);
  static const Color catMagenta = Color(0xFFEC4899);

  static const Color nightBg = Color(0xFF121212);
  static const Color nightSurface = Color(0xFF1C1C1E);
  static const Color nightCardAlt = Color(0xFF232634);
  static const Color nightInk = Color(0xFFF4F4F8);
  static const Color nightMuted = Color(0xFFA1A1AA);
  static const Color nightBorder = Color(0xFF3F3F46);

  static const Color successBg = Color(0xFFDCFCE7);
  static const Color successFg = Color(0xFF15803D);
  static const Color purplePillBg = Color(0xFFF3E8FF);
  static const Color purplePillFg = Color(0xFF6D28D9);
  static const Color dangerBg = Color(0xFFFEE2E2);
  static const Color dangerFg = Color(0xFFB91C1C);
  static const Color softBlueSurface = Color(0xFFEFF6FF);
  static const Color softPurpleSurface = Color(0xFFF5F3FF);
}

class SleeplyTheme {
  SleeplyTheme._();

  static TextTheme _buildTextTheme(TextTheme base, Color inkColor, Color mutedColor) {
    return base.copyWith(
      displayLarge: GoogleFonts.plusJakartaSans(
        color: inkColor,
        fontWeight: FontWeight.w800,
      ),
      displayMedium: GoogleFonts.plusJakartaSans(
        color: inkColor,
        fontWeight: FontWeight.w800,
      ),
      headlineLarge: GoogleFonts.plusJakartaSans(
        color: inkColor,
        fontWeight: FontWeight.w800,
      ),
      headlineMedium: GoogleFonts.plusJakartaSans(
        color: inkColor,
        fontWeight: FontWeight.w800,
      ),
      titleLarge: GoogleFonts.plusJakartaSans(
        color: inkColor,
        fontWeight: FontWeight.w800,
      ),
      titleMedium: GoogleFonts.plusJakartaSans(
        color: inkColor,
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: GoogleFonts.dmSans(
        color: inkColor,
        fontWeight: FontWeight.w500,
      ),
      bodyMedium: GoogleFonts.dmSans(
        color: inkColor,
        fontWeight: FontWeight.w500,
      ),
      bodySmall: GoogleFonts.dmSans(
        color: mutedColor,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: SleeplyColors.cream,
      colorScheme: const ColorScheme.light(
        primary: SleeplyColors.primary,
        secondary: SleeplyColors.accentYellow,
        tertiary: SleeplyColors.accentBlue,
        surface: SleeplyColors.surface,
        onPrimary: SleeplyColors.ink,
        onSecondary: SleeplyColors.ink,
        onSurface: SleeplyColors.ink,
        error: SleeplyColors.dangerFg,
      ),
      textTheme: _buildTextTheme(base.textTheme, SleeplyColors.ink, SleeplyColors.muted),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: SleeplyColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: SleeplyColors.ink, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: SleeplyColors.ink, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: SleeplyColors.primary, width: 2.0),
        ),
      ),
    );
  }

  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: SleeplyColors.nightBg,
      colorScheme: const ColorScheme.dark(
        primary: SleeplyColors.primary,
        secondary: SleeplyColors.accentYellow,
        tertiary: SleeplyColors.accentBlue,
        surface: SleeplyColors.nightSurface,
        onPrimary: SleeplyColors.ink,
        onSecondary: SleeplyColors.ink,
        onSurface: SleeplyColors.nightInk,
        error: SleeplyColors.primary,
      ),
      textTheme: _buildTextTheme(
        base.textTheme,
        SleeplyColors.nightInk,
        SleeplyColors.nightMuted,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: SleeplyColors.nightSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: SleeplyColors.nightBorder, width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: SleeplyColors.nightBorder, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: SleeplyColors.accentYellow, width: 2.0),
        ),
      ),
    );
  }
}
