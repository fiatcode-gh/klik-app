import 'package:flutter/material.dart';
import 'package:klik/core/theme/app_colors.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:klik/features/gallery/presentation/widgets/photo_grid_item.dart';

class PhotoGrid extends StatelessWidget {
  final List<Photo> photos;
  final Set<String> selectedPhotoIds;
  final bool isSelecting;
  final void Function(Photo) onPhotoTap;
  final void Function(Photo) onPhotoLongPress;

  const PhotoGrid({
    super.key,
    required this.photos,
    this.selectedPhotoIds = const {},
    this.isSelecting = false,
    required this.onPhotoTap,
    required this.onPhotoLongPress,
  });

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.photo_library_outlined,
              size: 64,
              color: AppColors.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'No photos yet',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Take some photos with the camera!',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(4),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: photos.length,
      itemBuilder: (context, index) {
        final photo = photos[index];
        return PhotoGridItem(
          photo: photo,
          isSelected: selectedPhotoIds.contains(photo.id),
          isSelecting: isSelecting,
          onTap: () => onPhotoTap(photo),
          onLongPress: () => onPhotoLongPress(photo),
        );
      },
    );
  }
}
