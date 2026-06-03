import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/gallery/data/datasources/gallery_local_data_source.dart';
import 'package:klik/features/gallery/domain/entities/photo.dart';
import 'package:klik/features/gallery/domain/repositories/gallery_repository.dart';

class GalleryRepositoryImpl implements GalleryRepository {
  final GalleryLocalDataSource localDataSource;

  GalleryRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, List<Photo>>> getPhotos() async {
    return localDataSource.getPhotos();
  }

  @override
  Future<Either<Failure, void>> deletePhotos(List<String> photoIds) async {
    return localDataSource.deletePhotos(photoIds);
  }

  @override
  Future<Either<Failure, Photo>> getPhotoById(String id) async {
    return localDataSource.getPhotoById(id);
  }

  @override
  Future<Either<Failure, void>> refreshPhotos() async {
    return localDataSource.refreshPhotos();
  }

  @override
  Future<Either<Failure, String>> savePhoto(
    String sourcePath, {
    String? filename,
  }) {
    return localDataSource.savePhoto(sourcePath, filename: filename);
  }
}
