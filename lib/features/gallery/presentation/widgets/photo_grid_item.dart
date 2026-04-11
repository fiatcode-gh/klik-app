import 'dart:io';
import 'package:flutter/material.dart';
import 'package:klik/core/theme/app_colors.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';

class PhotoGridItem extends StatelessWidget {
  final Photo photo;
  final bool isSelected;
  final bool isSelecting;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const PhotoGridItem({
    super.key,
    required this.photo,
    this.isSelected = false,
    this.isSelecting = false,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            color: AppColors.surfaceVariant,
            child: Image.file(
              File(photo.path),
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return const Icon(
                  Icons.broken_image,
                  color: AppColors.onSurfaceVariant,
                );
              },
            ),
          ),
          if (isSelecting && isSelected)
            Container(
              color: AppColors.selectionHighlight,
              child: const Icon(
                Icons.check_circle,
                color: AppColors.primary,
                size: 48,
              ),
            ),
        ],
      ),
    );
  }
}
