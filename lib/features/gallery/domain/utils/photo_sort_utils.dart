import 'package:klik/features/gallery/domain/entities/photo.dart';

/// Sorts a list of photos by creation date in descending order (newest first).
List<Photo> sortPhotosByDateDescending(List<Photo> photos) {
  final sorted = List<Photo>.from(photos);
  sorted.sort((a, b) => b.dateTime.compareTo(a.dateTime));
  return sorted;
}
