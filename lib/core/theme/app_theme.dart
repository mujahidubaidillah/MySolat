import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  AppTheme._();

  // Palet Zamrud (Emerald) & Emas Hangat (Warm Gold)
  static const Color emeraldDeep = Color(0xFF064E3B);
  static const Color emeraldPrimary = Color(0xFF0B6E53);
  static const Color emeraldAccent = Color(0xFF10B981);
  static const Color emeraldSoft = Color(0xFFE6F4EF);
  static const Color goldWarm = Color(0xFFD4A017);
  static const Color goldSoft = Color(0xFFFFF8E1);
  static const Color surfaceBg = Color(0xFFF5F7F6);
  static const Color cardBg = Colors.white;
  static const Color textPrimary = Color(0xFF122620);
  static const Color textSecondary = Color(0xFF526660);
  static const Color dangerRed = Color(0xFFC62828);
  static const Color dangerSoft = Color(0xFFFFEBEE);

  static ThemeData lightTheme() {
    final primaryFontFamily = GoogleFonts.plusJakartaSans().fontFamily;
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: primaryFontFamily,
      colorScheme: ColorScheme.fromSeed(
        seedColor: emeraldPrimary,
        primary: emeraldPrimary,
        secondary: goldWarm,
        surface: surfaceBg,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: surfaceBg,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamily: primaryFontFamily,
        bodyColor: textPrimary,
        displayColor: textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: emeraldDeep,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: primaryFontFamily,
          color: Colors.white,
          fontSize: 19,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE3ECE8), width: 1),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: emeraldSoft,
        elevation: 6,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: primaryFontFamily,
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? emeraldDeep : textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: isSelected ? emeraldDeep : textSecondary,
            size: 23,
          );
        }),
      ),
    );
  }

  static TextStyle arabicStyle({double fontSize = 24, Color? color}) {
    return TextStyle(
      fontFamily: GoogleFonts.amiri().fontFamily,
      fontSize: fontSize,
      height: 1.9,
      fontWeight: FontWeight.w700,
      color: color ?? textPrimary,
    );
  }
}
