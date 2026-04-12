import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';
import 'package:klik/features/camera/domain/repositories/camera_repository.dart';

class SetFlashMode {
  final CameraRepository repository;

  SetFlashMode(this.repository);

  Future<Either<Failure, void>> call(FlashMode mode) {
    return repository.setFlashMode(mode);
  }
}
