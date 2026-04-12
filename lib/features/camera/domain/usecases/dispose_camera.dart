import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/domain/repositories/camera_repository.dart';

class DisposeCamera {
  final CameraRepository repository;

  DisposeCamera(this.repository);

  Future<Either<Failure, void>> call() {
    return repository.dispose();
  }
}
