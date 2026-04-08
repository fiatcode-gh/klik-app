import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/core/theme/app_colors.dart';
import 'package:klik/core/services/permission_service.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:klik/features/gallery/domain/usecases/delete_photos.dart'
    as usecase;
import 'package:klik/features/gallery/domain/usecases/get_photos.dart'
    as usecase;
import 'package:klik/features/gallery/data/datasources/gallery_local_data_source.dart';
import 'package:klik/features/gallery/data/repositories/gallery_repository_impl.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_bloc.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_event.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_state.dart';
import 'package:klik/features/gallery/presentation/widgets/photo_grid.dart';
import 'package:klik/features/gallery/presentation/widgets/photo_grid_shimmer.dart';

class GalleryPage extends StatefulWidget {
  const GalleryPage({super.key});

  @override
  State<GalleryPage> createState() => _GalleryPageState();
}

class _GalleryPageState extends State<GalleryPage> {
  late GalleryBloc _galleryBloc;
  late PermissionService _permissionService;

  @override
  void initState() {
    super.initState();
    _permissionService = PermissionService();
    final galleryDataSource = GalleryLocalDataSource();
    final galleryRepository = GalleryRepositoryImpl(
      localDataSource: galleryDataSource,
    );
    _galleryBloc = GalleryBloc(
      getPhotos: usecase.GetPhotos(galleryRepository),
      deletePhotos: usecase.DeletePhotos(galleryRepository),
    );
    _loadPhotos();
  }

  Future<void> _loadPhotos() async {
    final hasStoragePermission = await _permissionService
        .requestStoragePermission();
    if (hasStoragePermission) {
      _galleryBloc.add(const LoadPhotos());
    }
  }

  @override
  void dispose() {
    _galleryBloc.close();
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
          listener: (context, state) {
            if (state is GalleryError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: AppColors.error,
                ),
              );
            }
          },
          builder: (context, state) {
            if (state is GalleryLoading) {
              return const PhotoGridShimmer();
            }

            if (state is GalleryLoaded) {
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

            return const Center(child: Text('Welcome to Klik Gallery'));
          },
        ),
      ),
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
