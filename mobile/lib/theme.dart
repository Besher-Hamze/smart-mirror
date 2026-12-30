import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ألوان LookWise: خمري وبرغندي على خلفية داكنة، مع وردي فاتح للتمييز ولون شمبانيا للمسات الذهبية.
class AppColors {
  static const bg = Color(0xFF140A0F);
  static const bgTop = Color(0xFF27101B);
  static const surface = Color(0xFF211018);
  static const wine = Color(0xFF9B2348);
  static const wineDeep = Color(0xFF5C0F28);
  static const rose = Color(0xFFF2A7B8);
  static const champagne = Color(0xFFE8C7A0);
  static const text = Color(0xFFF7EDF0);
  static const muted = Color(0xFFB59AA4);
  static const line = Color(0x1FFFFFFF);
  static const good = Color(0xFF5FD39A);
  static const amber = Color(0xFFF2B25C);
  static const bad = Color(0xFFFF6B6B);
}

const appName = 'LookWise';
const appTagline = 'مستشارك الذكي لإطلالة مثالية';

TextStyle display(double size, {FontWeight weight = FontWeight.w600, Color color = AppColors.text, double? height}) =>
    GoogleFonts.readexPro(fontSize: size, fontWeight: weight, color: color, height: height);

ThemeData buildTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.wine,
      onPrimary: Colors.white,
      secondary: AppColors.rose,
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
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: AppColors.rose)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
  );
}

/// لون ونص كل مستوى من مستويات النتيجة (نفس حدود الخادم: 85 / 70 / 55).
Color levelColor(String level) => switch (level) {
      'excellent' => AppColors.good,
      'very_good' => AppColors.champagne,
      'ok' => AppColors.amber,
      _ => AppColors.bad,
    };

String levelLabel(String level) => switch (level) {
      'excellent' => 'ممتاز',
      'very_good' => 'جيد جداً',
      'ok' => 'مقبول مع بعض التعديلات',
      _ => 'يحتاج إلى تغيير',
    };

Color hexColor(String hex) => Color(int.parse('FF${hex.replaceFirst('#', '')}', radix: 16));
