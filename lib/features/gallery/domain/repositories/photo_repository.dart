import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/domain/entities/photo_metadata.dart';

abstract class PhotoRepository {
  Future<Either<Failure, PhotoMetadata>> getMetadata(String photoPath);

  Future<Either<Failure, void>> sharePhoto(String photoPath);

  Future<Either<Failure, void>> copyToClipboard(String photoPath);
}
