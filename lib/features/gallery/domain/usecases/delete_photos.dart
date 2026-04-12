import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';

class DeletePhotos {
  final GalleryRepository repository;

  DeletePhotos(this.repository);

  Future<Either<Failure, void>> call(List<String> photoIds) {
    return repository.deletePhotos(photoIds);
  }
}
