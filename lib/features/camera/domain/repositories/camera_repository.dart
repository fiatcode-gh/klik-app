import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';

abstract class CameraRepository {
  Future<Either<Failure, void>> initialize();

  Future<Either<Failure, void>> dispose();

  Future<Either<Failure, void>> setFlashMode(FlashMode mode);

  Future<Either<Failure, FlashMode>> getFlashMode();

  Future<Either<Failure, String>> capturePhoto();

  Future<Either<Failure, bool>> isFlashSupported();
}
