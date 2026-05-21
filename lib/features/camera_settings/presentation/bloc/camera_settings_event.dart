import 'package:equatable/equatable.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';

abstract class CameraSettingsEvent extends Equatable {
  const CameraSettingsEvent();

  @override
  List<Object?> get props => [];
}

class LoadSettingsEvent extends CameraSettingsEvent {
  const LoadSettingsEvent();
}

class SelectFormatEvent extends CameraSettingsEvent {
  final CaptureFormat format;
  const SelectFormatEvent(this.format);

  @override
  List<Object?> get props => [format];
}

class SelectStyleEvent extends CameraSettingsEvent {
  final CameraStyle? style;
  const SelectStyleEvent(this.style);

  @override
  List<Object?> get props => [style];
}

class ToggleMenuEvent extends CameraSettingsEvent {
  const ToggleMenuEvent();
}

class CloseMenuEvent extends CameraSettingsEvent {
  const CloseMenuEvent();
}
