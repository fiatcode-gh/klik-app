import 'package:camera/camera.dart' hide FlashMode;
import 'package:equatable/equatable.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';

abstract class CameraState extends Equatable {
  const CameraState();

  @override
  List<Object?> get props => [];
}

class CameraInitial extends CameraState {
  const CameraInitial();
}

class CameraInitializing extends CameraState {
  const CameraInitializing();
}

class CameraReady extends CameraState {
  final FlashMode flashMode;
  final bool isFlashSupported;
  final CameraController? controller;
  final String? lastPhotoPath;

  const CameraReady({
    required this.flashMode,
    this.isFlashSupported = true,
    this.controller,
    this.lastPhotoPath,
  });

  CameraReady copyWith({
    FlashMode? flashMode,
    bool? isFlashSupported,
    CameraController? controller,
    String? lastPhotoPath,
  }) {
    return CameraReady(
      flashMode: flashMode ?? this.flashMode,
      isFlashSupported: isFlashSupported ?? this.isFlashSupported,
      controller: controller ?? this.controller,
      lastPhotoPath: lastPhotoPath ?? this.lastPhotoPath,
    );
  }

  @override
  List<Object?> get props => [flashMode, isFlashSupported, lastPhotoPath];
}

class CameraCapturing extends CameraState {
  final FlashMode flashMode;
  final CameraController? controller;

  const CameraCapturing({required this.flashMode, this.controller});

  @override
  List<Object?> get props => [flashMode];
}

class CameraCaptureSuccess extends CameraState {
  final String photoPath;
  final FlashMode flashMode;

  const CameraCaptureSuccess({
    required this.photoPath,
    required this.flashMode,
  });

  @override
  List<Object?> get props => [photoPath, flashMode];
}

class CameraError extends CameraState {
  final String message;

  const CameraError({required this.message});

  @override
  List<Object?> get props => [message];
}
