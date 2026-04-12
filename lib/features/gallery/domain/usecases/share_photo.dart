import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/repositories/photo_repository.dart';

class SharePhoto {
  final PhotoRepository repository;

  SharePhoto(this.repository);

  Future<Either<Failure, void>> call(String photoPath) {
    return repository.sharePhoto(photoPath);
  }
}
