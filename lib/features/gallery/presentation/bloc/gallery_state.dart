import 'package:equatable/equatable.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';

abstract class GalleryState extends Equatable {
  const GalleryState();

  @override
  List<Object?> get props => [];
}

class GalleryInitial extends GalleryState {
  const GalleryInitial();
}

class GalleryLoading extends GalleryState {
  const GalleryLoading();
}

class GalleryLoaded extends GalleryState {
  final List<Photo> photos;
  final Set<String> selectedPhotoIds;
  final bool isSelecting;

  const GalleryLoaded({
    required this.photos,
    this.selectedPhotoIds = const {},
    this.isSelecting = false,
  });

  GalleryLoaded copyWith({
    List<Photo>? photos,
    Set<String>? selectedPhotoIds,
    bool? isSelecting,
  }) {
    return GalleryLoaded(
      photos: photos ?? this.photos,
      selectedPhotoIds: selectedPhotoIds ?? this.selectedPhotoIds,
      isSelecting: isSelecting ?? this.isSelecting,
    );
  }

  bool isSelected(Photo photo) => selectedPhotoIds.contains(photo.id);

  int get selectedCount => selectedPhotoIds.length;

  bool get hasSelection => selectedPhotoIds.isNotEmpty;

  @override
  List<Object?> get props => [photos, selectedPhotoIds, isSelecting];
}

class GalleryError extends GalleryState {
  final String message;

  const GalleryError({required this.message});

  @override
  List<Object?> get props => [message];
}

class GalleryDeleting extends GalleryState {
  final List<Photo> photos;
  final int deletedCount;
  final Set<String> selectedPhotoIds;
  final bool isSelecting;

  const GalleryDeleting({
    required this.photos,
    this.deletedCount = 0,
    this.selectedPhotoIds = const {},
    this.isSelecting = false,
  });

  @override
  List<Object?> get props => [
    photos,
    deletedCount,
    selectedPhotoIds,
    isSelecting,
  ];
}

class PhotoViewing extends GalleryState {
  final List<Photo> photos;
  final int currentIndex;
  final Set<String> selectedPhotoIds;
  final bool isSelecting;

  const PhotoViewing({
    required this.photos,
    required this.currentIndex,
    this.selectedPhotoIds = const {},
    this.isSelecting = false,
  });

  Photo get currentPhoto => photos[currentIndex];

  bool get hasPrevious => currentIndex > 0;

  bool get hasNext => currentIndex < photos.length - 1;

  bool isSelected(Photo photo) => selectedPhotoIds.contains(photo.id);

  PhotoViewing copyWith({
    List<Photo>? photos,
    int? currentIndex,
    Set<String>? selectedPhotoIds,
    bool? isSelecting,
  }) {
    return PhotoViewing(
      photos: photos ?? this.photos,
      currentIndex: currentIndex ?? this.currentIndex,
      selectedPhotoIds: selectedPhotoIds ?? this.selectedPhotoIds,
      isSelecting: isSelecting ?? this.isSelecting,
    );
  }

  @override
  List<Object?> get props => [
    photos,
    currentIndex,
    selectedPhotoIds,
    isSelecting,
  ];
}
