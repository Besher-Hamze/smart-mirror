import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ألوان التطبيق: خلفية داكنة متل المراية، ذهبي للتمييز، وفيروزي للذكاء الاصطناعي.
class AppColors {
  static const bg = Color(0xFF0A1016);
  static const bgTop = Color(0xFF101C25);
  static const surface = Color(0xFF131E27);
  static const gold = Color(0xFFE3A15A);
  static const goldDeep = Color(0xFFC77A2A);
  static const teal = Color(0xFF4FC3D4);
  static const text = Color(0xFFEAF1F5);
  static const muted = Color(0xFF8FA3B0);
  static const line = Color(0x1FFFFFFF);
  static const good = Color(0xFF4CC38A);
  static const bad = Color(0xFFEF6B6B);
}

TextStyle display(double size, {FontWeight weight = FontWeight.w600, Color color = AppColors.text, double? height}) =>
    GoogleFonts.readexPro(fontSize: size, fontWeight: weight, color: color, height: height);

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.gold,
      onPrimary: Color(0xFF1B1206),
      secondary: AppColors.teal,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      error: AppColors.bad,
    ),
  );
  final text = GoogleFonts.ibmPlexSansArabicTextTheme(base.textTheme)
      .apply(bodyColor: AppColors.text, displayColor: AppColors.text);
  return base.copyWith(
    textTheme: text,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surface,
      contentTextStyle: GoogleFonts.ibmPlexSansArabic(color: AppColors.text, fontSize: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: .05),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.gold)),
    ),
  );
}

/// لون ونص كل مستوى من مستويات النتيجة (نفس حدود السيرفر: 85 / 70 / 55).
Color levelColor(String level) => switch (level) {
      'excellent' => AppColors.good,
      'very_good' => AppColors.teal,
      'ok' => AppColors.gold,
      _ => AppColors.bad,
    };

String levelLabel(String level) => switch (level) {
      'excellent' => 'ممتاز',
      'very_good' => 'كتير منيح',
      'ok' => 'مقبول مع شوية تعديلات',
      _ => 'بدو تغيير',
    };

Color hexColor(String hex) => Color(int.parse('FF${hex.replaceFirst('#', '')}', radix: 16));
