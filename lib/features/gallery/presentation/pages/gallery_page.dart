import 'package:flutter/material.dart';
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
  State<GalleryPage> createState() =>
      _GalleryPageState(galleryBloc: galleryBloc);
}

class _GalleryPageState extends State<GalleryPage> {
  late final GalleryBloc _galleryBloc;

  _GalleryPageState({required GalleryBloc galleryBloc})
    : _galleryBloc = galleryBloc;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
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

  Widget _buildGalleryContent(BuildContext context, GalleryLoaded state) {
    return Column(
      children: [
        if (state.isSelecting) _buildSelectionBar(context, state),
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
          Text(
            '${state.selectedCount} selected',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Row(
            children: [
              TextButton(
                onPressed: () => _galleryBloc.add(const ClearSelection()),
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
      _galleryBloc.add(SelectPhoto(photo));
    }
  }

  void _showDeleteConfirmation(BuildContext context, GalleryLoaded state) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Photos'),
        content: Text(
          'Are you sure you want to delete ${state.selectedCount} photo${state.selectedCount == 1 ? '' : 's'}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _galleryBloc.add(const DeleteSelectedPhotos());
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
