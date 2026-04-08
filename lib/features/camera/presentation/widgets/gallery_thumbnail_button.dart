import 'dart:io';
import 'package:flutter/material.dart';
import 'package:klik/core/theme/app_colors.dart';

class GalleryThumbnailButton extends StatelessWidget {
  final String? lastPhotoPath;
  final VoidCallback onTap;

  const GalleryThumbnailButton({
    super.key,
    this.lastPhotoPath,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.onBackground, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: lastPhotoPath != null
            ? Image.file(
                File(lastPhotoPath!),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.photo_library,
                  color: AppColors.onBackground,
                ),
              )
            : const Icon(Icons.photo_library, color: AppColors.onBackground),
      ),
    );
  }
}
