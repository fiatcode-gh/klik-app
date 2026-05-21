import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';

abstract class CameraSettingsRepository {
  Future<Either<Failure, CaptureFormat>> loadFormat();
  Future<Either<Failure, void>> saveFormat(CaptureFormat format);
  Future<Either<Failure, CameraStyle?>> loadStyle();
  Future<Either<Failure, void>> saveStyle(CameraStyle? style);
}
