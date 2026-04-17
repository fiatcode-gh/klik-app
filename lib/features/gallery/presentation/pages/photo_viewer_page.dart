import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/core/di/injection_container.dart';
import 'package:klik/core/theme/app_colors.dart';
import 'package:klik/features/gallery/domain/entities/photo_metadata.dart';
import 'package:klik/features/gallery/domain/usecases/get_photo_metadata.dart';
import 'package:klik/features/gallery/domain/usecases/share_photo.dart';
import 'package:klik/features/gallery/domain/usecases/copy_photo_to_clipboard.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_bloc.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_event.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_state.dart';

class PhotoViewerPage extends StatefulWidget {
  final GalleryBloc galleryBloc;

  const PhotoViewerPage({super.key, required this.galleryBloc});

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage>
    with SingleTickerProviderStateMixin {
  late PageController _pageController;
  late GetPhotoMetadata _getMetadata;
  late SharePhoto _sharePhoto;
  late CopyPhotoToClipboard _copyToClipboard;

  bool _showChrome = true;
  late AnimationController _chromeController;
  late Animation<double> _chromeOpacity;

  @override
  void initState() {
    super.initState();
    final state = widget.galleryBloc.state;
    if (state is PhotoViewing) {
      _pageController = PageController(initialPage: state.currentIndex);
    } else {
      _pageController = PageController(initialPage: 0);
    }
    _getMetadata = sl<GetPhotoMetadata>();
    _sharePhoto = sl<SharePhoto>();
    _copyToClipboard = sl<CopyPhotoToClipboard>();

    _chromeController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _chromeOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _chromeController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    _chromeController.dispose();
    super.dispose();
  }

  void _toggleChrome() {
    setState(() {
      _showChrome = !_showChrome;
      if (_showChrome) {
        _chromeController.reverse();
      } else {
        _chromeController.forward();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: widget.galleryBloc,
      child: Scaffold(
        backgroundColor: Colors.black,
        extendBodyBehindAppBar: true,
        appBar: _showChrome ? _buildAppBar(context) : null,
        body: GestureDetector(
          onTap: _toggleChrome,
          onVerticalDragEnd: (details) {
            // Swipe down to dismiss
            if (details.primaryVelocity! > 300) {
              Navigator.of(context).pop();
            }
          },
          child: BlocBuilder<GalleryBloc, GalleryState>(
            builder: (context, state) {
              if (state is! PhotoViewing) {
                return const Center(child: Text('No photo selected'));
              }

              return PageView.builder(
                controller: _pageController,
                itemCount: state.photos.length,
                onPageChanged: (index) {
                  widget.galleryBloc.add(
                    ViewPhoto(photo: state.photos[index], index: index),
                  );
                },
                itemBuilder: (context, index) {
                  return _AnimatedPhotoViewerItem(
                    photo: state.photos[index],
                    isCurrentPage: index == state.currentIndex,
                  );
                },
              );
            },
          ),
        ),
        bottomNavigationBar: _showChrome ? _buildBottomBar(context) : null,
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.black.withValues(alpha: 0.5),
      foregroundColor: Colors.white,
      elevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      actions: [
        IconButton(
          icon: const Icon(Icons.share),
          onPressed: _shareCurrentPhoto,
        ),
        IconButton(
          icon: const Icon(Icons.copy),
          onPressed: _copyCurrentPhotoToClipboard,
        ),
        IconButton(
          icon: const Icon(Icons.info_outline),
          onPressed: () => _showMetadata(context),
        ),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.5),
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 8,
        bottom: MediaQuery.of(context).padding.bottom + 8,
      ),
      child: BlocBuilder<GalleryBloc, GalleryState>(
        builder: (context, state) {
          if (state is! PhotoViewing) return const SizedBox.shrink();

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  '${state.currentIndex + 1} / ${state.photos.length}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: Colors.white),
                ),
              ),
              Row(
                children: [
                  if (state.hasPrevious)
                    IconButton(
                      icon: const Icon(Icons.chevron_left, color: Colors.white),
                      onPressed: () => _goToPrevious(state),
                    ),
                  if (state.hasNext)
                    IconButton(
                      icon: const Icon(
                        Icons.chevron_right,
                        color: Colors.white,
                      ),
                      onPressed: () => _goToNext(state),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  void _goToPrevious(PhotoViewing state) {
    if (state.currentIndex > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _goToNext(PhotoViewing state) {
    if (state.currentIndex < state.photos.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _shareCurrentPhoto() async {
    final state = widget.galleryBloc.state;
    if (state is! PhotoViewing) return;

    final result = await _sharePhoto(state.currentPhoto.path);
    if (mounted) {
      result.fold(
        (failure) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message ?? 'Failed to share')),
        ),
        (_) => null,
      );
    }
  }

  void _copyCurrentPhotoToClipboard() async {
    final state = widget.galleryBloc.state;
    if (state is! PhotoViewing) return;

    final result = await _copyToClipboard(state.currentPhoto.path);
    if (mounted) {
      result.fold(
        (failure) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message ?? 'Failed to copy')),
        ),
        (_) => ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo path copied to clipboard')),
        ),
      );
    }
  }

  void _showMetadata(BuildContext context) async {
    final state = widget.galleryBloc.state;
    if (state is! PhotoViewing) return;

    final result = await _getMetadata(state.currentPhoto.path);

    if (mounted) {
      result.fold(
        (failure) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message ?? 'Failed to load metadata')),
        ),
        (metadata) => _showMetadataSheet(context, metadata),
      );
    }
  }

  void _showMetadataSheet(BuildContext context, PhotoMetadata metadata) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.onSurfaceMuted,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('Photo Info', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            _buildMetadataRow('File', metadata.fileName),
            _buildMetadataRow('Date', metadata.dateTime.toString()),
            _buildMetadataRow('Size', metadata.fileSizeFormatted),
            _buildMetadataRow('Resolution', metadata.resolutionFormatted),
            _buildMetadataRow('Orientation', metadata.orientationLabel),
            SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
          ],
        ),
      ),
    );
  }

  Widget _buildMetadataRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppColors.onSurfaceVariant),
          ),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppColors.onSurface),
          ),
        ],
      ),
    );
  }
}

/// Animated photo viewer item with fade-in
class _AnimatedPhotoViewerItem extends StatefulWidget {
  final dynamic photo;
  final bool isCurrentPage;

  const _AnimatedPhotoViewerItem({
    required this.photo,
    required this.isCurrentPage,
  });

  @override
  State<_AnimatedPhotoViewerItem> createState() =>
      _AnimatedPhotoViewerItemState();
}

class _AnimatedPhotoViewerItemState extends State<_AnimatedPhotoViewerItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    if (widget.isCurrentPage) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(_AnimatedPhotoViewerItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isCurrentPage && !oldWidget.isCurrentPage) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: InteractiveViewer(
        minScale: 1.0,
        maxScale: 4.0,
        child: Center(
          child: Image.file(
            File(widget.photo.path),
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
      ),
    );
  }
}
