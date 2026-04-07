import 'dart:io';
import 'package:flutter/material.dart';
import 'package:klik/core/theme/app_colors.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';

class PhotoViewerItem extends StatelessWidget {
  final Photo photo;

  const PhotoViewerItem({super.key, required this.photo});

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      minScale: 1.0,
      maxScale: 4.0,
      child: Center(
        child: Image.file(
          File(photo.path),
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              color: AppColors.surfaceVariant,
              child: const Center(
                child: Icon(
                  Icons.broken_image,
                  size: 64,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
