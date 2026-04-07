import 'package:dartz/dartz.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/repositories/photo_repository.dart';

class CopyPhotoToClipboard {
  final PhotoRepository repository;

  CopyPhotoToClipboard(this.repository);

  Future<Either<Failure, void>> call(String photoPath) {
    return repository.copyToClipboard(photoPath);
  }
}
