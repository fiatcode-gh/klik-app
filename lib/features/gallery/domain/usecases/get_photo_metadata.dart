import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo_metadata.dart';
import 'package:klik/features/gallery/domain/repositories/photo_repository.dart';

class GetPhotoMetadata {
  final PhotoRepository repository;

  GetPhotoMetadata(this.repository);

  Future<Either<Failure, PhotoMetadata>> call(String photoPath) {
    return repository.getMetadata(photoPath);
  }
}
