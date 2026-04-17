import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/core/theme/app_colors.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_bloc.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_event.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_state.dart';
import 'package:klik/features/gallery/presentation/widgets/photo_grid.dart';
import 'package:klik/features/gallery/presentation/widgets/photo_grid_shimmer.dart';
import 'package:klik/features/gallery/presentation/pages/photo_viewer_page.dart';

class GalleryPage extends StatefulWidget {
  final GalleryBloc galleryBloc;

  const GalleryPage({super.key, required this.galleryBloc});

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage>
    with SingleTickerProviderStateMixin {
  late final GalleryBloc _galleryBloc;

  late AnimationController _selectionBarController;
  late Animation<Offset> _selectionBarSlide;
  late Animation<double> _selectionBarFade;

  @override
  void initState() {
    super.initState();
    _galleryBloc = widget.galleryBloc;

    _selectionBarController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _selectionBarSlide =
        Tween<Offset>(begin: const Offset(0, -1), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _selectionBarController,
            curve: Curves.easeOut,
          ),
        );
    _selectionBarFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _selectionBarController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _selectionBarController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _galleryBloc,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: _buildAppBar(),
        body: BlocConsumer<GalleryBloc, GalleryState>(
          listenWhen: (previous, current) =>
              current is PhotoViewing && previous is! PhotoViewing,
          listener: (context, state) {
            if (state is GalleryError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: AppColors.error,
                ),
              );
            }
            if (state is PhotoViewing) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PhotoViewerPage(galleryBloc: _galleryBloc),
                ),
              );
            }
          },
          builder: (context, state) {
            if (state is GalleryLoading) {
              return const PhotoGridShimmer();
            }

            if (state is GalleryLoaded) {
              _updateSelectionBarAnimation(state.isSelecting);
              return _buildGalleryContent(context, state);
            }

            if (state is PhotoViewing) {
              return _buildGalleryContent(
                context,
                GalleryLoaded(
                  photos: state.photos,
                  selectedPhotoIds: state.selectedPhotoIds,
                  isSelecting: state.isSelecting,
                ),
              );
            }

            return const Center(child: Text('Welcome to Klik Gallery'));
          },
        ),
      ),
    );
  }

  void _updateSelectionBarAnimation(bool isSelecting) {
    if (isSelecting &&
        _selectionBarController.status != AnimationStatus.forward) {
      _selectionBarController.forward();
    } else if (!isSelecting &&
        _selectionBarController.status != AnimationStatus.reverse) {
      _selectionBarController.reverse();
    }
  }

  Widget _buildGalleryContent(BuildContext context, GalleryLoaded state) {
    return Column(
      children: [
        SlideTransition(
          position: _selectionBarSlide,
          child: FadeTransition(
            opacity: _selectionBarFade,
            child: state.isSelecting
                ? _buildSelectionBar(context, state)
                : const SizedBox.shrink(),
          ),
        ),
        Expanded(
          child: PhotoGrid(
            photos: state.photos,
            selectedPhotoIds: state.selectedPhotoIds,
            isSelecting: state.isSelecting,
            onPhotoTap: (photo) => _onPhotoTap(context, state, photo),
            onPhotoLongPress: (photo) =>
                _onPhotoLongPress(context, state, photo),
          ),
        ),
      ],
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: const Text('Klik Gallery'),
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.onBackground,
    );
  }

  Widget _buildSelectionBar(BuildContext context, GalleryLoaded state) {
    return Container(
      color: AppColors.surfaceVariant,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              '${state.selectedCount} selected',
              key: ValueKey(state.selectedCount),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          Row(
            children: [
              TextButton(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  _galleryBloc.add(const ClearSelection());
                },
                child: const Text('Cancel'),
              ),
              IconButton(
                icon: const Icon(Icons.delete),
                color: AppColors.error,
                onPressed: () => _showDeleteConfirmation(context, state),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _onPhotoTap(BuildContext context, GalleryLoaded state, Photo photo) {
    if (state.isSelecting) {
      if (state.selectedPhotoIds.contains(photo.id)) {
        _galleryBloc.add(DeselectPhoto(photo));
      } else {
        HapticFeedback.selectionClick();
        _galleryBloc.add(SelectPhoto(photo));
      }
    } else {
      final index = state.photos.indexWhere((p) => p.id == photo.id);
      _galleryBloc.add(ViewPhoto(photo: photo, index: index));
    }
  }

  void _onPhotoLongPress(
    BuildContext context,
    GalleryLoaded state,
    Photo photo,
  ) {
    if (!state.isSelecting) {
      HapticFeedback.mediumImpact();
      _galleryBloc.add(SelectPhoto(photo));
    }
  }

  void _showDeleteConfirmation(BuildContext context, GalleryLoaded state) {
    HapticFeedback.heavyImpact();
    showDialog(
      context: context,
      builder: (context) => _DeleteConfirmationDialog(
        selectedCount: state.selectedCount,
        onConfirm: () {
          Navigator.of(context).pop();
          _galleryBloc.add(const DeleteSelectedPhotos());
        },
      ),
    );
  }
}

class _DeleteConfirmationDialog extends StatefulWidget {
  final int selectedCount;
  final VoidCallback onConfirm;

  const _DeleteConfirmationDialog({
    required this.selectedCount,
    required this.onConfirm,
  });

  @override
  State<_DeleteConfirmationDialog> createState() =>
      _DeleteConfirmationDialogState();
}

class _DeleteConfirmationDialogState extends State<_DeleteConfirmationDialog>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.elasticOut,
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: AlertDialog(
        backgroundColor: AppColors.surface,
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.error),
            const SizedBox(width: 8),
            const Text('Delete Photos'),
          ],
        ),
        content: Text(
          'Are you sure you want to delete ${widget.selectedCount} photo${widget.selectedCount == 1 ? '' : 's'}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: widget.onConfirm,
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
