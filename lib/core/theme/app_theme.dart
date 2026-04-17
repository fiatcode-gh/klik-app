import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get dark {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.dark(
        primary: AppColors.primary,
        secondary: AppColors.secondary,
        surface: AppColors.surface,
        error: AppColors.error,
        onPrimary: AppColors.background,
        onSecondary: AppColors.onBackground,
        onSurface: AppColors.onSurface,
        onError: AppColors.onBackground,
      ),
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.onBackground,
        elevation: 0,
        centerTitle: true,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.background,
        elevation: 4,
      ),
      iconTheme: const IconThemeData(color: AppColors.onSurfaceVariant),
      textTheme: _cinematicTextTheme,
      dividerColor: AppColors.divider,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceElevated,
        contentTextStyle: GoogleFonts.sourceSans3(
          color: AppColors.onSurface,
          fontSize: 14,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titleTextStyle: GoogleFonts.bebasNeue(
          fontSize: 24,
          letterSpacing: 2,
          color: AppColors.onSurface,
        ),
        contentTextStyle: GoogleFonts.sourceSans3(
          fontSize: 14,
          color: AppColors.onSurfaceVariant,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        modalBackgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
    );
  }

  static TextTheme get _cinematicTextTheme {
    return TextTheme(
      // Display - Bebas Neue for cinematic headers
      displayLarge: GoogleFonts.bebasNeue(
        fontSize: 57,
        fontWeight: FontWeight.w400,
        letterSpacing: 2,
        color: AppColors.onBackground,
      ),
      displayMedium: GoogleFonts.bebasNeue(
        fontSize: 45,
        fontWeight: FontWeight.w400,
        letterSpacing: 1.5,
        color: AppColors.onBackground,
      ),
      displaySmall: GoogleFonts.bebasNeue(
        fontSize: 36,
        fontWeight: FontWeight.w400,
        letterSpacing: 1,
        color: AppColors.onBackground,
      ),
      // Headlines - Bebas Neue
      headlineLarge: GoogleFonts.bebasNeue(
        fontSize: 32,
        fontWeight: FontWeight.w400,
        letterSpacing: 1,
        color: AppColors.onBackground,
      ),
      headlineMedium: GoogleFonts.bebasNeue(
        fontSize: 28,
        fontWeight: FontWeight.w400,
        letterSpacing: 1,
        color: AppColors.onBackground,
      ),
      headlineSmall: GoogleFonts.bebasNeue(
        fontSize: 24,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.5,
        color: AppColors.onBackground,
      ),
      // Title - Source Sans Pro
      titleLarge: GoogleFonts.sourceSans3(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: AppColors.onBackground,
      ),
      titleMedium: GoogleFonts.sourceSans3(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.onBackground,
      ),
      titleSmall: GoogleFonts.sourceSans3(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.onBackground,
      ),
      // Body - Source Sans Pro
      bodyLarge: GoogleFonts.sourceSans3(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: AppColors.onBackground,
      ),
      bodyMedium: GoogleFonts.sourceSans3(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: AppColors.onBackground,
      ),
      bodySmall: GoogleFonts.sourceSans3(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: AppColors.onSurfaceVariant,
      ),
      // Labels - Source Sans Pro
      labelLarge: GoogleFonts.sourceSans3(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.onBackground,
      ),
      labelMedium: GoogleFonts.sourceSans3(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.onBackground,
      ),
      labelSmall: GoogleFonts.sourceSans3(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: AppColors.onSurfaceMuted,
        letterSpacing: 0.5,
      ),
    );
  }
}
