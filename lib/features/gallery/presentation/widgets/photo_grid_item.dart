import 'package:flutter/material.dart';
import 'package:klik/core/theme/app_colors.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';

class PhotoGridItem extends StatefulWidget {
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
  State<PhotoGridItem> createState() => _PhotoGridItemState();
}

class _PhotoGridItemState extends State<PhotoGridItem> {
  AssetEntity? _assetEntity;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAssetEntity();
  }

  Future<void> _loadAssetEntity() async {
    final entity = await AssetEntity.fromId(widget.photo.id);
    if (mounted) {
      setState(() {
        _assetEntity = entity;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: AppColors.surfaceVariant, child: _buildImage()),
          if (widget.isSelecting && widget.isSelected)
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

  Widget _buildImage() {
    if (_isLoading || _assetEntity == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    return AssetEntityImage(
      _assetEntity!,
      isOriginal: false,
      thumbnailSize: const ThumbnailSize(200, 200),
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return const Icon(
          Icons.broken_image,
          color: AppColors.onSurfaceVariant,
        );
      },
    );
  }
}
