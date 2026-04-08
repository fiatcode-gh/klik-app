import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:klik/features/camera/domain/entities/flash_mode.dart';
import 'package:klik/features/camera/domain/usecases/initialize_camera.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/capture_photo.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/set_flash_mode.dart'
    as usecase;
import 'package:klik/features/camera/domain/usecases/dispose_camera.dart'
    as usecase;
import 'package:klik/features/camera/presentation/camera_controller_provider.dart';
import 'package:klik/features/camera/presentation/bloc/camera_event.dart';
import 'package:klik/features/camera/presentation/bloc/camera_state.dart';

class CameraBloc extends Bloc<CameraEvent, CameraState> {
  final usecase.InitializeCamera initializeCamera;
  final usecase.CapturePhoto capturePhoto;
  final usecase.SetFlashMode setFlashMode;
  final usecase.DisposeCamera disposeCamera;
  final CameraControllerProvider controllerProvider;

  CameraBloc({
    required this.initializeCamera,
    required this.capturePhoto,
    required this.setFlashMode,
    required this.disposeCamera,
    required this.controllerProvider,
  }) : super(const CameraInitial()) {
    on<InitializeCameraEvent>(_onInitializeCamera);
    on<DisposeCameraEvent>(_onDisposeCamera);
    on<ToggleFlashEvent>(_onToggleFlash);
    on<SetFlashModeEvent>(_onSetFlashMode);
    on<CapturePhotoEvent>(_onCapturePhoto);
  }

  Future<void> _onInitializeCamera(
    InitializeCameraEvent event,
    Emitter<CameraState> emit,
  ) async {
    emit(const CameraInitializing());

    final result = await initializeCamera();

    result.fold(
      (failure) => emit(
        CameraError(message: failure.message ?? 'Camera initialization failed'),
      ),
      (_) => emit(CameraReady(
        flashMode: FlashMode.off,
        controller: controllerProvider.controller,
      )),
    );
  }

  Future<void> _onDisposeCamera(
    DisposeCameraEvent event,
    Emitter<CameraState> emit,
  ) async {
    await disposeCamera();
    emit(const CameraInitial());
  }

  Future<void> _onToggleFlash(
    ToggleFlashEvent event,
    Emitter<CameraState> emit,
  ) async {
    final currentState = state;
    if (currentState is! CameraReady) return;

    final newFlashMode = currentState.flashMode.next();
    await _setFlashModeAndEmit(newFlashMode, currentState, emit);
  }

  Future<void> _onSetFlashMode(
    SetFlashModeEvent event,
    Emitter<CameraState> emit,
  ) async {
    final currentState = state;
    if (currentState is! CameraReady) return;

    await _setFlashModeAndEmit(event.mode, currentState, emit);
  }

  Future<void> _setFlashModeAndEmit(
    FlashMode mode,
    CameraReady currentState,
    Emitter<CameraState> emit,
  ) async {
    final result = await setFlashMode(mode);

    result.fold(
      (failure) {
        emit(
          CameraError(
            message: failure.message ?? 'Failed to set flash mode',
          ),
        );
        emit(currentState);
      },
      (_) => emit(currentState.copyWith(flashMode: mode)),
    );
  }

  Future<void> _onCapturePhoto(
    CapturePhotoEvent event,
    Emitter<CameraState> emit,
  ) async {
    final currentState = state;
    if (currentState is! CameraReady) return;

    emit(CameraCapturing(
      flashMode: currentState.flashMode,
      controller: currentState.controller,
    ));

    final result = await capturePhoto();

    result.fold(
      (failure) => emit(
        CameraError(message: failure.message ?? 'Failed to capture photo'),
      ),
      (photoPath) {
        emit(
          CameraCaptureSuccess(
            photoPath: photoPath,
            flashMode: currentState.flashMode,
          ),
        );
        emit(CameraReady(
          flashMode: currentState.flashMode,
          controller: currentState.controller,
        ));
      },
    );
  }
}
