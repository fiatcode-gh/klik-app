import 'package:equatable/equatable.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';

abstract class GalleryEvent extends Equatable {
  const GalleryEvent();

  @override
  List<Object?> get props => [];
}

class LoadPhotos extends GalleryEvent {
  const LoadPhotos();
}

class RefreshPhotos extends GalleryEvent {
  const RefreshPhotos();
}

class SelectPhoto extends GalleryEvent {
  final Photo photo;

  const SelectPhoto(this.photo);

  @override
  List<Object?> get props => [photo];
}

class DeselectPhoto extends GalleryEvent {
  final Photo photo;

  const DeselectPhoto(this.photo);

  @override
  List<Object?> get props => [photo];
}

class TogglePhotoSelection extends GalleryEvent {
  final Photo photo;

  const TogglePhotoSelection(this.photo);

  @override
  List<Object?> get props => [photo];
}

class ClearSelection extends GalleryEvent {
  const ClearSelection();
}

class DeleteSelectedPhotos extends GalleryEvent {
  const DeleteSelectedPhotos();
}

class ViewPhoto extends GalleryEvent {
  final Photo photo;
  final int index;

  const ViewPhoto({required this.photo, required this.index});

  @override
  List<Object?> get props => [photo, index];
}

class ClosePhotoViewer extends GalleryEvent {
  const ClosePhotoViewer();
}
