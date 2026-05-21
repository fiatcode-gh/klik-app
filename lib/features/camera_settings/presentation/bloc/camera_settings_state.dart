import 'package:equatable/equatable.dart';
import 'package:klik/features/camera_settings/domain/entities/camera_style.dart';
import 'package:klik/features/camera_settings/domain/entities/capture_format.dart';

class CameraSettingsState extends Equatable {
  final CaptureFormat format;
  final CameraStyle? style;
  final bool isMenuOpen;

  const CameraSettingsState({
    this.format = CaptureFormat.jpeg,
    this.style,
    this.isMenuOpen = false,
  });

  bool get styleIsAvailable => format.supportsStyleApplication;

  CameraSettingsState copyWith({
    CaptureFormat? format,
    CameraStyle? style,
    bool clearStyle = false,
    bool? isMenuOpen,
  }) {
    return CameraSettingsState(
      format: format ?? this.format,
      style: clearStyle ? null : (style ?? this.style),
      isMenuOpen: isMenuOpen ?? this.isMenuOpen,
    );
  }

  @override
  List<Object?> get props => [format, style, isMenuOpen];
}
