// Central design-token file (Section 11).
// Every color/spacing/radius in the app should pull from here so the
// "premium futuristic" look stays consistent everywhere.
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const deepNavy = Color(0xFF0A1F3D);
  static const midBlue = Color(0xFF1E3A6E);
  static const skyBlue = Color(0xFF4A7FC9);
  static const glassWhite = Color(0x1AFFFFFF); // ~10% opacity white
  static const glassBorder = Color(0x33FFFFFF);
  static const accent = Color(0xFF5EA8FF);
  static const textLight = Color(0xFFF5F8FF);
  static const textMutedLight = Color(0xB3F5F8FF);

  static const lightBg = Color(0xFFF3F6FC);
  static const textDark = Color(0xFF111A2E);
}

class AppRadius {
  static const sm = 12.0;
  static const md = 18.0;
  static const lg = 24.0;
  static const pill = 999.0;
}

class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

class AppTheme {
  static LinearGradient get backgroundGradient => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [AppColors.deepNavy, AppColors.midBlue, AppColors.skyBlue],
      );

  static ThemeData get darkTheme {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.deepNavy,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.accent,
        surface: AppColors.midBlue,
      ),
      textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
        bodyColor: AppColors.textLight,
        displayColor: AppColors.textLight,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
    );
  }

  static ThemeData get lightTheme {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.lightBg,
      colorScheme: base.colorScheme.copyWith(
        primary: AppColors.skyBlue,
      ),
      textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
        bodyColor: AppColors.textDark,
        displayColor: AppColors.textDark,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
    );
  }
}

/// Reusable "glass panel" decoration — the core visual signature of the app.
BoxDecoration glassDecoration({double radius = AppRadius.lg}) {
  return BoxDecoration(
    color: AppColors.glassWhite,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: AppColors.glassBorder, width: 1),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withOpacity(0.15),
        blurRadius: 20,
        offset: const Offset(0, 8),
      ),
    ],
  );
}
