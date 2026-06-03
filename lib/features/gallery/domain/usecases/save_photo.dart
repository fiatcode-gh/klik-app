import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';

class SavePhoto {
  final GalleryRepository repository;

  SavePhoto(this.repository);

  Future<Either<Failure, String>> call(
    String sourcePath, {
    String? filename,
  }) {
    return repository.savePhoto(sourcePath, filename: filename);
  }
}
