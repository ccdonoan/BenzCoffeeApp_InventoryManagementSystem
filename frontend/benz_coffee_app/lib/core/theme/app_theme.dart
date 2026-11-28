import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class BenzColors {
  // Brand Palette
  static const Color primaryBrown = Color(0xFF704232);
  static const Color darkEspresso = Color(0xFF34241F);
  static const Color secondary = Color(0xFF3E2723);
  static const Color warmCream = Color(0xFFFFF8F4);
  static const Color surfaceCream = Color(0xFFFAF4F4);
  static const Color paleBeige = Color(0xFFEBDAD2);
  static const Color mutedTerracotta = Color(0xFFAD836F);
  static const Color accentBrown = Color(0xFF8B5947);
  static const Color chartBrown = Color(0xFF8A7261);
  static const Color dateColor = Color(0xFFA4745E);

  // Status & Feedback Colors
  static const Color lowStockBg = Color(0xFFFFD57D);
  static const Color lowStockText = Color(0xFFA4550F);
  static const Color inStockBg = Color(0xFFB4E0B3);
  static const Color inStockText = Color(0xFF16680F);
  static const Color dangerBg = Color(0xFFFFBBBC);
  static const Color dangerText = Color(0xFFB81D1F);
  static const Color purpleBadge = Color(0xFFF3E5F5);
  static const Color purpleText = Color(0xFF7B1FA2);
  static const Color greyBadge = Color(0xFFEEEEEE);
  static const Color greyText = Color(0xFF616161);

  // Input & Surface Backgrounds
  static const Color inputBg = Color(0xFFF5F0E5);
  static const Color inputStroke = Color(0xFF6F4131);
  static const Color white = Color(0xFFFFFFFF);
  static const Color cardShadow = Color(0x14000000);
}

/// Shared page-header text styles. These are the exact styles used by the
/// RECIPES header, so every screen's title/subtitle stays identical.
class BenzText {
  static const TextStyle pageTitle = TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 0.5);
  static const TextStyle pageSubtitle = TextStyle(fontSize: 15, color: Color(0xFF424242)); // = Colors.grey.shade800
}

class BenzTheme {
  static ThemeData get themeData {
    return ThemeData(
      scaffoldBackgroundColor: BenzColors.surfaceCream,
      colorScheme: ColorScheme.fromSeed(
        seedColor: BenzColors.primaryBrown,
        primary: BenzColors.primaryBrown,
        surface: BenzColors.surfaceCream,
      ),
      textTheme: GoogleFonts.poppinsTextTheme().copyWith(
        headlineLarge: GoogleFonts.poppins(fontSize: 26, fontWeight: FontWeight.bold, color: BenzColors.darkEspresso),
        headlineMedium: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w600, color: BenzColors.darkEspresso),
        titleMedium: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: BenzColors.darkEspresso),
        bodyLarge: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.normal, color: BenzColors.darkEspresso),
        bodyMedium: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.normal, color: BenzColors.darkEspresso),
        labelMedium: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w500, color: BenzColors.secondary),
      ),
    );
  }
}