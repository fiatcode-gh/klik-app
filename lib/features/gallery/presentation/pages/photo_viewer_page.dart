import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/core/theme/app_colors.dart';
import 'package:klik/features/gallery/domain/usecases/get_photo_metadata.dart'
    as usecase;
import 'package:klik/features/gallery/domain/usecases/share_photo.dart'
    as usecase;
import 'package:klik/features/gallery/domain/usecases/copy_photo_to_clipboard.dart'
    as usecase;
import 'package:klik/features/gallery/domain/entities/photo_metadata.dart';
import 'package:klik/features/gallery/data/datasources/gallery_local_data_source.dart';
import 'package:klik/features/gallery/data/repositories/photo_repository_impl.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_bloc.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_event.dart';
import 'package:klik/features/gallery/presentation/bloc/gallery_state.dart';
import 'package:klik/features/gallery/presentation/widgets/photo_viewer_item.dart';

class PhotoViewerPage extends StatefulWidget {
  final GalleryBloc galleryBloc;

  const PhotoViewerPage({super.key, required this.galleryBloc});

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage> {
  late PageController _pageController;
  late usecase.GetPhotoMetadata _getMetadata;
  late usecase.SharePhoto _sharePhoto;
  late usecase.CopyPhotoToClipboard _copyToClipboard;

  @override
  void initState() {
    super.initState();
    final state = widget.galleryBloc.state;
    if (state is PhotoViewing) {
      _pageController = PageController(initialPage: state.currentIndex);
    }
    _initializeUseCases();
  }

  void _initializeUseCases() {
    final galleryDataSource = GalleryLocalDataSource();
    final photoRepo = PhotoRepositoryImpl(localDataSource: galleryDataSource);

    _getMetadata = usecase.GetPhotoMetadata(photoRepo);
    _sharePhoto = usecase.SharePhoto(photoRepo);
    _copyToClipboard = usecase.CopyPhotoToClipboard(photoRepo);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: widget.galleryBloc,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: _buildAppBar(context),
        body: BlocBuilder<GalleryBloc, GalleryState>(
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
                return PhotoViewerItem(photo: state.photos[index]);
              },
            );
          },
        ),
        bottomNavigationBar: _buildBottomBar(context),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.onBackground,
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
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: BlocBuilder<GalleryBloc, GalleryState>(
        builder: (context, state) {
          if (state is! PhotoViewing) return const SizedBox.shrink();

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${state.currentIndex + 1} / ${state.photos.length}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (state.hasPrevious)
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _goToPrevious(state),
                ),
              if (state.hasNext)
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _goToNext(state),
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
      builder: (context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Photo Info', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            _buildMetadataRow('File', metadata.fileName),
            _buildMetadataRow('Date', metadata.dateTime.toString()),
            _buildMetadataRow('Size', metadata.fileSizeFormatted),
            _buildMetadataRow('Resolution', metadata.resolutionFormatted),
            _buildMetadataRow('Orientation', metadata.orientationLabel),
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
          Text(value, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}
