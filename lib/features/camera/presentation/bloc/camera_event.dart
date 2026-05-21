import 'package:equatable/equatable.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';

abstract class CameraEvent extends Equatable {
  const CameraEvent();

  @override
  List<Object?> get props => [];
}

class InitializeCameraEvent extends CameraEvent {
  const InitializeCameraEvent();
}

class DisposeCameraEvent extends CameraEvent {
  const DisposeCameraEvent();
}

class ToggleFlashEvent extends CameraEvent {
  const ToggleFlashEvent();
}

class SetFlashModeEvent extends CameraEvent {
  final FlashMode mode;

  const SetFlashModeEvent(this.mode);

  @override
  List<Object?> get props => [mode];
}

class CapturePhotoEvent extends CameraEvent {
  final CameraStyle? style;

  const CapturePhotoEvent({this.style});

  @override
  List<Object?> get props => [style];
}
