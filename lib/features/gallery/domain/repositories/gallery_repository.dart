import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';

abstract class GalleryRepository {
  Future<Either<Failure, List<Photo>>> getPhotos();

  Future<Either<Failure, void>> deletePhotos(List<String> photoIds);

  Future<Either<Failure, Photo>> getPhotoById(String id);

  Future<Either<Failure, void>> refreshPhotos();

  Future<Either<Failure, String>> savePhoto(
    String sourcePath, {
    String? filename,
  });
}
