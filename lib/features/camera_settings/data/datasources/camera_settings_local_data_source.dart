import 'package:fpdart/fpdart.dart';
import 'package:klik/core/errors/failures.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CameraSettingsLocalDataSource {
  static const _kFormat = 'camera_settings.format';
  static const _kStyle = 'camera_settings.style';

  final SharedPreferences _prefs;

  CameraSettingsLocalDataSource({required SharedPreferences prefs})
    : _prefs = prefs;

  Future<Either<Failure, CaptureFormat>> readFormat() async {
    try {
      final raw = _prefs.getString(_kFormat);
      if (raw == null) return right(CaptureFormat.jpeg);
      return right(
        CaptureFormat.values.firstWhere(
          (f) => f.name == raw,
          orElse: () => CaptureFormat.jpeg,
        ),
      );
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, void>> writeFormat(CaptureFormat format) async {
    try {
      await _prefs.setString(_kFormat, format.name);
      return right(null);
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, CameraStyle?>> readStyle() async {
    try {
      final raw = _prefs.getString(_kStyle);
      if (raw == null) return right(null);
      return right(
        CameraStyle.values.firstWhere(
          (s) => s.name == raw,
          orElse: () => CameraStyle.values.first,
        ),
      );
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }

  Future<Either<Failure, void>> writeStyle(CameraStyle? style) async {
    try {
      if (style == null) {
        await _prefs.remove(_kStyle);
      } else {
        await _prefs.setString(_kStyle, style.name);
      }
      return right(null);
    } catch (e) {
      return left(StorageFailure(message: e.toString()));
    }
  }
}
