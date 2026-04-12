import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/data/datasources/camera_local_data_source.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';
import 'package:klik/features/camera/domain/repositories/camera_repository.dart';

class CameraRepositoryImpl implements CameraRepository {
  final CameraLocalDataSource localDataSource;

  CameraRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, void>> initialize() async {
    return localDataSource.initialize();
  }

  @override
  Future<Either<Failure, void>> dispose() async {
    return localDataSource.dispose();
  }

  @override
  Future<Either<Failure, void>> setFlashMode(FlashMode mode) async {
    return localDataSource.setFlashMode(mode);
  }

  @override
  Future<Either<Failure, FlashMode>> getFlashMode() async {
    return localDataSource.getFlashMode();
  }

  @override
  Future<Either<Failure, String>> capturePhoto() async {
    return localDataSource.capturePhoto();
  }

  @override
  Future<Either<Failure, bool>> isFlashSupported() async {
    return localDataSource.isFlashSupported();
  }
}
