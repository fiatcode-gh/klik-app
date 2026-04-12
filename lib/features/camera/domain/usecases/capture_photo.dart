import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/domain/repositories/camera_repository.dart';

class CapturePhoto {
  final CameraRepository repository;

  CapturePhoto(this.repository);

  Future<Either<Failure, String>> call() {
    return repository.capturePhoto();
  }
}
