import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera_settings/data/datasources/camera_settings_local_data_source.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:klik/features/camera_settings/domain/repositories/camera_settings_repository.dart';

class CameraSettingsRepositoryImpl implements CameraSettingsRepository {
  final CameraSettingsLocalDataSource localDataSource;

  CameraSettingsRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, CaptureFormat>> loadFormat() =>
      localDataSource.readFormat();

  @override
  Future<Either<Failure, void>> saveFormat(CaptureFormat format) =>
      localDataSource.writeFormat(format);

  @override
  Future<Either<Failure, CameraStyle?>> loadStyle() =>
      localDataSource.readStyle();

  @override
  Future<Either<Failure, void>> saveStyle(CameraStyle? style) =>
      localDataSource.writeStyle(style);
}
