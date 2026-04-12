import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera/domain/repositories/camera_repository.dart';

class InitializeCamera {
  final CameraRepository repository;

  InitializeCamera(this.repository);

  Future<Either<Failure, void>> call() {
    return repository.initialize();
  }
}
