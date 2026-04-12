import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';

class GetPhotos {
  final GalleryRepository repository;

  GetPhotos(this.repository);

  Future<Either<Failure, List<Photo>>> call() {
    return repository.getPhotos();
  }
}
