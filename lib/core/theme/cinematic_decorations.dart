import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'app_colors.dart';

/// Shared cinematic visual effects and decorations
class CinematicDecorations {
  CinematicDecorations._();

  // === Glow Effects ===

  /// Amber glow for selected/active elements
  static List<BoxShadow> amberGlow({double intensity = 0.5}) {
    return [
      BoxShadow(
        color: AppColors.primary.withValues(alpha: 0.3 * intensity),
        blurRadius: 12,
        spreadRadius: 2,
      ),
      BoxShadow(
        color: AppColors.primary.withValues(alpha: 0.15 * intensity),
        blurRadius: 24,
        spreadRadius: 4,
      ),
    ];
  }

  /// Soft ambient glow for cards
  static List<BoxShadow> ambientGlow() {
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.3),
        blurRadius: 8,
        offset: const Offset(0, 4),
      ),
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.2),
        blurRadius: 16,
        offset: const Offset(0, 8),
      ),
    ];
  }

  /// Elevated surface shadow for layered depth
  static List<BoxShadow> elevatedShadow() {
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.4),
        blurRadius: 20,
        offset: const Offset(0, 10),
      ),
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.3),
        blurRadius: 10,
        offset: const Offset(0, 5),
      ),
    ];
  }

  // === Gradients ===

  /// Frosted glass effect for overlays
  static BoxDecoration frostedGlass({double opacity = 0.8}) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.surface.withValues(alpha: opacity),
          AppColors.surfaceVariant.withValues(alpha: opacity),
        ],
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white.withValues(alpha: 0.1), width: 1),
    );
  }

  /// Amber gradient for accent elements
  static BoxDecoration amberGradient() {
    return BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.primaryLight,
          AppColors.primary,
          AppColors.primaryDark,
        ],
      ),
      borderRadius: BorderRadius.circular(8),
      boxShadow: amberGlow(intensity: 0.3),
    );
  }

  /// Metallic capture button effect — rounded rectangle matching viewfinder radius.
  static BoxDecoration captureButtonGradient() {
    return BoxDecoration(
      gradient: RadialGradient(
        center: const Alignment(-0.3, -0.3),
        radius: 0.8,
        colors: [
          AppColors.primaryLight,
          AppColors.primary,
          AppColors.primaryDark,
        ],
        stops: const [0.0, 0.5, 1.0],
      ),
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.4),
          blurRadius: 15,
          spreadRadius: 2,
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.3),
          blurRadius: 8,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  // === Shimmer Loading ===

  /// Cinematic shimmer for loading states - wraps child with shimmer effect
  static Widget withShimmer({
    required Widget child,
    Duration duration = const Duration(milliseconds: 1500),
  }) {
    return Shimmer.fromColors(
      baseColor: AppColors.shimmerBase,
      highlightColor: AppColors.shimmerHighlight,
      period: duration,
      child: child,
    );
  }

  // === Vignette ===

  /// Subtle vignette for camera preview
  static List<BoxShadow> vignette({double intensity = 0.3}) {
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: intensity),
        blurRadius: 0,
        spreadRadius: 100,
      ),
    ];
  }

  // === Borders ===

  /// Subtle divider border
  static Border dividerBorder() {
    return Border(bottom: BorderSide(color: AppColors.divider, width: 1));
  }

  /// Selected item border
  static Border selectedBorder({double width = 3}) {
    return Border.all(color: AppColors.primary, width: width);
  }

  /// Focused item border
  static Border focusedBorder() {
    return Border.all(
      color: AppColors.primary.withValues(alpha: 0.5),
      width: 2,
    );
  }
}
