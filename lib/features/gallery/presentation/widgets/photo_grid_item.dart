import 'package:flutter/material.dart';
import 'package:klik/core/theme/app_colors.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';

/// Caches [AssetEntity] instances by photo ID to avoid repeated DB lookups.
class _AssetEntityCache {
  static final Map<String, AssetEntity> _cache = {};
  static final Map<String, bool> _loading = {};

  static Future<AssetEntity?> getAssetEntity(String photoId) async {
    if (_cache.containsKey(photoId)) {
      return _cache[photoId];
    }
    if (_loading[photoId] == true) {
      // Wait for existing load to complete
      while (_loading[photoId] == true) {
        await Future.delayed(const Duration(milliseconds: 50));
      }
      return _cache[photoId];
    }
    _loading[photoId] = true;
    try {
      final entity = await AssetEntity.fromId(photoId);
      if (entity != null) {
        _cache[photoId] = entity;
      }
      return entity;
    } finally {
      _loading[photoId] = false;
    }
  }

  static void clearCache() {
    _cache.clear();
    _loading.clear();
  }
}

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
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _loadAssetEntity();
  }

  Future<void> _loadAssetEntity() async {
    try {
      final entity = await _AssetEntityCache.getAssetEntity(widget.photo.id);
      if (mounted) {
        setState(() {
          _assetEntity = entity;
          _isLoading = false;
          _isError = entity == null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isError = true;
        });
      }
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
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(4),
            ),
            clipBehavior: Clip.antiAlias,
            child: _buildImage(),
          ),
          if (widget.isSelecting && widget.isSelected) _buildSelectionOverlay(),
        ],
      ),
    );
  }

  Widget _buildSelectionOverlay() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.selectionHighlight,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.primary, width: 3),
      ),
      child: const Center(
        child: Icon(Icons.check_circle, color: AppColors.primary, size: 36),
      ),
    );
  }

  Widget _buildImage() {
    if (_isLoading) {
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.onSurfaceVariant,
          ),
        ),
      );
    }

    if (_isError || _assetEntity == null) {
      return const Center(
        child: Icon(
          Icons.broken_image,
          color: AppColors.onSurfaceVariant,
          size: 32,
        ),
      );
    }

    return AssetEntityImage(
      _assetEntity!,
      isOriginal: false,
      thumbnailSize: const ThumbnailSize(200, 200),
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return const Center(
          child: Icon(
            Icons.broken_image,
            color: AppColors.onSurfaceVariant,
            size: 32,
          ),
        );
      },
    );
  }
}
