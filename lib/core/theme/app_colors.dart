import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // === Cinematic Dark Palette ===

  // Primary - Rich amber/gold warmth (cinema-inspired)
  static const Color primary = Color(0xFFFFB300);
  static const Color primaryLight = Color(0xFFFFD54F);
  static const Color primaryDark = Color(0xFFE65100);

  // Secondary - Deep orange accent
  static const Color secondary = Color(0xFFFF6D00);

  // Capture button - Metallic amber
  static const Color captureButton = Color(0xFFFFB300);
  static const Color captureButtonPressed = Color(0xFFFF8F00);

  // Flash indicators - color-coded for visibility
  static const Color flashOn = Color(0xFFFFEB3B);
  static const Color flashOff = Color(0xFF616161);
  static const Color flashAuto = Color(0xFF00BCD4);

  // Base surfaces - Deep blacks for cinema feel
  static const Color background = Color(0xFF0A0A0A);
  static const Color surface = Color(0xFF141414);
  static const Color surfaceVariant = Color(0xFF1E1E1E);

  // Elevated surfaces for depth
  static const Color surfaceElevated = Color(0xFF242424);
  static const Color surfaceOverlay = Color(0xFF2A2A2A);

  // Text colors
  static const Color onBackground = Color(0xFFFFFFFF);
  static const Color onSurface = Color(0xFFFFFFFF);
  static const Color onSurfaceVariant = Color(0xFF9E9E9E);

  // Text with reduced emphasis
  static const Color onSurfaceMuted = Color(0xFF757575);

  // Functional colors
  static const Color error = Color(0xFFFF5252);
  static const Color success = Color(0xFF4CAF50);

  // Selection - amber glow
  static const Color selectionHighlight = Color(0x40FFB300);
  static const Color selectionBorder = Color(0xFFFFB300);

  // Decorative
  static const Color divider = Color(0xFF2C2C2C);
  static const Color shimmerBase = Color(0xFF1A1A1A);
  static const Color shimmerHighlight = Color(0xFF2A2A2A);
}
