import 'package:flutter/material.dart';
import 'package:klik/core/theme/app_colors.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';

class FlashToggleButton extends StatelessWidget {
  final FlashMode flashMode;
  final VoidCallback onTap;
  final bool isSupported;

  const FlashToggleButton({
    super.key,
    required this.flashMode,
    required this.onTap,
    this.isSupported = true,
  });

  IconData _getIcon() {
    switch (flashMode) {
      case FlashMode.off:
        return Icons.flash_off;
      case FlashMode.on:
        return Icons.flash_on;
      case FlashMode.auto:
        return Icons.flash_auto;
    }
  }

  Color _getColor() {
    switch (flashMode) {
      case FlashMode.off:
        return AppColors.flashOff;
      case FlashMode.on:
        return AppColors.flashOn;
      case FlashMode.auto:
        return AppColors.flashAuto;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!isSupported) {
      return const SizedBox.shrink();
    }

    return IconButton(
      icon: Icon(_getIcon()),
      color: _getColor(),
      iconSize: 28,
      onPressed: onTap,
    );
  }
}
