import 'package:flutter/material.dart';
import 'package:klik/core/theme/app_colors.dart';

class CaptureButton extends StatelessWidget {
  final VoidCallback onTap;
  final bool isCapturing;

  const CaptureButton({
    super.key,
    required this.onTap,
    this.isCapturing = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isCapturing ? null : onTap,
      child: Container(
        width: 80,
        height: 80,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isCapturing
              ? AppColors.captureButtonPressed
              : AppColors.captureButton,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: isCapturing
            ? const Center(
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 3,
                ),
              )
            : null,
      ),
    );
  }
}
